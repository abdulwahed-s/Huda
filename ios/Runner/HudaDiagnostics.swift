// Crash-reporting capture for iOS and macOS (plan Phase 5).
//
// The same file lives in `ios/Runner/` and `macos/Runner/`. Keep the two
// byte-identical (platform code goes in `#if os(iOS)` / `#if os(macOS)`
// blocks). macOS also uses `HudaApplication` (bottom of the file) as its
// `NSPrincipalClass`.
//
// Native code captures, persists and hands over; Dart maps, scrubs and sends
// (principle 2). There is no signal or Mach exception handler here
// (principle 1): the OS records crashes through MetricKit, and the only hook
// is the language-level NSException handler, which always chains to the
// previous one.

#if os(iOS)
import BackgroundTasks
@preconcurrency import Flutter
import UIKit
import os
#else
import Cocoa
@preconcurrency import FlutterMacOS
#endif
import CryptoKit
import Foundation
import MachO
import MetricKit

/// The C entry point for `NSSetUncaughtExceptionHandler`. No captures; any
/// thread, so not main-actor isolated.
nonisolated private let hudaUncaughtExceptionHandler: @convention(c) (NSException) -> Void = { exception in
  HudaDiagnostics.handleUncaughtException(exception)
}

/// Files, all under the Dart diagnostics directory (`Application Support/
/// diagnostics/`, plus the bundle id on macOS, the same rule as
/// path_provider), which is excluded from backup:
/// - `inbox/nsx-<pid>-<epochMs>[-u<uptimeMs>].json`: an uncaught NSException
/// - `inbox/mx-<sha256 prefix>.json`: one MetricKit diagnostic payload, as
///   delivered (`payload`), plus the typed fields Dart can't get from JSON
/// - `inbox/mxm-<sha256 prefix>.json`: a metric payload's app exit counts
/// - `inbox/handled-<pid>-<epochMs>-n<seq>.json`: an approved handled failure
/// - `native_state.json`: count batch, pipeline stats, the payload seen-set,
///   and the last process states of earlier runs
/// - `process_state`: this run's build, session, route (`setProcessState`),
///   and `clean_exit` once `applicationWillTerminate` ran
///
/// - `inbox/nsc-<pid>-<epochMs>-n<seq>.json` (macOS): an exception AppKit
///   caught on the main thread and reported (the app went on)
///
/// `start()` does only two things on the main thread: it installs the
/// exception handler and registers the MetricKit subscriber. Everything else
/// runs on a `.utility` queue. MetricKit payloads are written synchronously
/// inside the callback (they are delivered once).
///
/// `@unchecked Sendable`: every mutable value is guarded by `memoryLock`,
/// `ioLock` or `handlerLock` (statics), as noted where it is declared.
final class HudaDiagnostics: NSObject, @unchecked Sendable {
  static let shared = HudaDiagnostics()
  static let channelName = "com.aw.huda/diagnostics"

  private static let maxInboxFiles = 50
  private static let maxInboxBytes = 2 * 1024 * 1024
  private static let maxReadBytes = 1024 * 1024
  private static let maxPayloadBytes = 900 * 1024
  private static let maxHandledPerProcess = 20
  private static let maxCaughtPerProcess = 8
  private static let maxSeen = 256
  private static let maxHistory = 8
  private static let maxFrames = 64

  /// The handler that was installed before ours (chained), and the first
  /// one we saw (called if a later handler re-enters ours). Written under
  /// `handlerLock`.
  nonisolated(unsafe) private static var previousHandler: (@convention(c) (NSException) -> Void)?
  nonisolated(unsafe) private static var originalHandler: (@convention(c) (NSException) -> Void)?
  nonisolated(unsafe) private static var handlerInstalled = false
  private static let handlerLock = NSLock()
  /// Threads inside our handler, including those only chaining, under `handlerLock`.
  nonisolated(unsafe) private static var activeThreads = Set<pthread_t>()

  #if os(macOS)
  /// AppKit can report the very same object during uncaught-exception
  /// termination. Guarded by the existing handler lock.
  nonisolated(unsafe) private static weak var uncaughtException: NSException?
  #endif

  private let queue = DispatchQueue(label: "com.aw.huda.diagnostics", qos: .utility)
  /// Guards the inbox, `native_state.json` and `process_state`.
  private let ioLock = NSLock()
  /// Guards the in-memory values below.
  private let memoryLock = NSLock()
  private var processStartMs: Int?
  private var sessionId: String?
  private var foreground = false
  private var route: String?
  private var stateUpdatedMs: Int?
  private var cleanExit = false
  private var handledCount = 0
  private var caughtCount = 0
  private var caughtDropped = 0
  private var handlerReplaced = 0
  private var started = false
  private var subscriber: NSObject?

  private override init() { super.init() }

  // MARK: - Start

  /// The first statement of launch. Installs the chained NSException handler
  /// and the MetricKit subscriber; the rest runs on the utility queue.
  func start() {
    guard !started else { return }
    started = true
    Self.installHandler()
    if #available(iOS 14.0, macOS 12.0, *) {
      let subscriber = HudaMetricSubscriber()
      self.subscriber = subscriber
      MXMetricManager.shared.add(subscriber)
    }
    queue.async { [self] in prepare() }
  }

  /// `applicationWillTerminate`: a normal quit, not a kill. Written
  /// synchronously, the process ends right after.
  func markCleanExit() {
    memoryLock.lock()
    cleanExit = true
    let named = sessionId != nil
    memoryLock.unlock()
    guard named else { return }
    ioLock.lock()
    writeProcessStateFile()
    ioLock.unlock()
  }

  private func prepare() {
    let startMs = Self.processStartMs()
    memoryLock.lock()
    processStartMs = startMs
    memoryLock.unlock()
    ioLock.lock()
    defer { ioLock.unlock() }
    guard let directory = Self.directory, inbox() != nil else { return }
    _ = Self.excludeFromBackup(directory)
    var state = loadState()
    // The previous run's state: kept (it names its session and build for
    // MetricKit records without a pid, and says whether it quit cleanly).
    if let previous = readJSONObject(Self.processStateURL), let pid = previous["pid"] as? Int,
      pid != Int(getpid())
    {
      state.addHistory(Self.plainValues(previous))
    }
    if let url = Self.processStateURL { try? FileManager.default.removeItem(at: url) }
    if #available(iOS 14.0, macOS 12.0, *) {
      for payload in MXMetricManager.shared.pastDiagnosticPayloads {
        _ = persistDiagnostic(payload, state: &state)
      }
      for payload in MXMetricManager.shared.pastPayloads {
        _ = persistMetric(payload, state: &state)
      }
    }
    // Launches that never collect (background-only, no consent yet) must
    // not grow the inbox without bound.
    let evicted = enforceCaps()
    if evicted > 0 { addStat(&state, "native_evicted", evicted) }
    saveState(state)
    #if HUDA_LAB
    Self.scheduleLabTriggerFromArguments()
    #endif
  }

  // MARK: - Paths

  static let directory: URL? = {
    guard var base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
      return nil
    }
    #if os(macOS)
    if let identifier = Bundle.main.bundleIdentifier { base.appendPathComponent(identifier, isDirectory: true) }
    #endif
    return base.appendingPathComponent("diagnostics", isDirectory: true)
  }()

  private static var inboxURL: URL? { directory?.appendingPathComponent("inbox", isDirectory: true) }
  private static var stateURL: URL? { directory?.appendingPathComponent("native_state.json") }
  private static var processStateURL: URL? { directory?.appendingPathComponent("process_state") }

  /// The inbox, created if needed.
  private func inbox() -> URL? {
    guard let url = Self.inboxURL else { return nil }
    do {
      try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
      return url
    } catch {
      return nil
    }
  }

  /// Excluding a directory excludes everything in it (`install_id`, the
  /// outbox, sessions, the inbox). Principle 10.
  @discardableResult
  static func excludeFromBackup(_ url: URL) -> Bool {
    var target = url
    var values = URLResourceValues()
    values.isExcludedFromBackup = true
    do {
      try target.setResourceValues(values)
      return true
    } catch {
      return false
    }
  }

  private static let namePattern = try? NSRegularExpression(
    pattern: "^(nsx|nsc|mx|mxm|handled)-[A-Za-z0-9-]{1,80}\\.json$")

  private static func isInboxName(_ name: String) -> Bool {
    guard let pattern = namePattern else { return false }
    return pattern.firstMatch(in: name, range: NSRange(name.startIndex..., in: name)) != nil
  }

  // MARK: - NSException

  private static func installHandler() {
    handlerLock.lock()
    defer { handlerLock.unlock() }
    guard !handlerInstalled else { return }
    let current = NSGetUncaughtExceptionHandler()
    previousHandler = current
    originalHandler = current
    NSSetUncaughtExceptionHandler(hudaUncaughtExceptionHandler)
    handlerInstalled = true
  }

  private static func isOurs(_ handler: (@convention(c) (NSException) -> Void)?) -> Bool {
    guard let handler else { return false }
    return unsafeBitCast(handler, to: UnsafeRawPointer.self)
      == unsafeBitCast(hudaUncaughtExceptionHandler, to: UnsafeRawPointer.self)
  }

  /// Chain check (plan Phase 4 item 2, same on Apple): a plugin or SDK may
  /// have replaced the handler after launch. Counted as `handler_replaced`,
  /// then ours goes back on top and chains to theirs. If theirs calls ours
  /// again, ours sees the re-entry and only calls the original handler.
  ///
  /// Known gaps, both rare and both accepted:
  /// 1. Concurrent throws: the second thread to throw while the first is
  ///    still inside our handler writes no record (one per crash is enough;
  ///    the process is ending) but still chains to `previousHandler`, so the
  ///    SDK behind us sees it. A thread that re-enters our handler (through
  ///    a handler we chained to) calls only `originalHandler`.
  /// 2. A second replacement: if SDK A replaced ours (we re-wrapped and
  ///    chain to A) and SDK B later replaces ours again, `previousHandler`
  ///    becomes B and A is reached only if B chains to what it saw (ours:
  ///    that call is a re-entry, which goes to the original handler, not to
  ///    A). Keeping a list would fix it; no SDK in this app replaces the
  ///    handler today, and `handler_replaced` makes it visible.
  private func verifyChain() {
    Self.handlerLock.lock()
    let current = NSGetUncaughtExceptionHandler()
    var replaced = false
    if Self.handlerInstalled && !Self.isOurs(current) {
      Self.previousHandler = current
      NSSetUncaughtExceptionHandler(hudaUncaughtExceptionHandler)
      replaced = true
    }
    Self.handlerLock.unlock()
    if replaced {
      memoryLock.lock()
      handlerReplaced += 1
      memoryLock.unlock()
    }
  }

  static func handleUncaughtException(_ exception: NSException) {
    let me = pthread_self()
    handlerLock.lock()
    let shouldRecord = activeThreads.isEmpty
    let entered = activeThreads.insert(me).inserted
    let next = entered ? previousHandler : originalHandler
    #if os(macOS)
    if shouldRecord { uncaughtException = exception }
    #endif
    handlerLock.unlock()
    guard entered else {
      // A replacement handler chained back on this same thread.
      next?(exception)
      return
    }
    defer {
      handlerLock.lock()
      activeThreads.remove(me)
      handlerLock.unlock()
    }
    if shouldRecord { shared.writeException(exception) }
    next?(exception)
  }

  /// Synchronous, on the throwing thread, while the process is still intact
  /// (this is not a signal handler). Never waits on a lock.
  private func writeException(_ exception: NSException) {
    let now = Self.nowMs()
    var startMs: Int?
    var state: [String: Any]?
    if memoryLock.try() {
      startMs = processStartMs
      state = processStateSummary()
      memoryLock.unlock()
    }
    let (record, uptime) = Self.exceptionRecord(exception, now: now, startMs: startMs, state: state)
    guard JSONSerialization.isValidJSONObject(record),
      let data = try? JSONSerialization.data(withJSONObject: record),
      let inbox = inbox()
    else { return }
    let name = "nsx-\(getpid())-\(now)" + (uptime.map { "-u\($0)" } ?? "") + ".json"
    try? data.write(to: inbox.appendingPathComponent(name), options: .atomic)
  }

  #if os(macOS)
  /// Snapshot the throw at the AppKit callback. Keep at most eight records
  /// per process, including any still waiting for the event loop to resume.
  @MainActor
  func recordCaughtException(_ exception: NSException) {
    let now = Self.nowMs()
    memoryLock.lock()
    guard caughtCount < Self.maxCaughtPerProcess else {
      caughtDropped += 1
      memoryLock.unlock()
      return
    }
    caughtCount += 1
    let sequence = caughtCount
    let startMs = processStartMs
    let state = processStateSummary()
    memoryLock.unlock()

    var (record, _) = Self.exceptionRecord(exception, now: now, startMs: startMs, state: state)
    record["caught"] = "appkit"
    guard JSONSerialization.isValidJSONObject(record),
      let data = try? JSONSerialization.data(withJSONObject: record)
    else { return }
    let name = "nsc-\(getpid())-\(now)-n\(sequence).json"

    // Returning from reportException alone does not establish recovery: its
    // caller can still rethrow before returning to the main event loop.
    DispatchQueue.main.async { [self] in
      Self.handlerLock.lock()
      let wasUncaught = Self.uncaughtException === exception
      Self.handlerLock.unlock()
      guard !wasUncaught else { return }

      queue.async { [self] in
        ioLock.lock()
        defer { ioLock.unlock() }
        guard let inbox = inbox() else { return }
        do {
          try data.write(to: inbox.appendingPathComponent(name), options: .atomic)
        } catch {
          var state = loadState()
          addStat(&state, "native_write_failures")
          saveState(state)
        }
      }
    }
  }
  #endif

  /// One NSException as a record, and the process uptime it names.
  private static func exceptionRecord(
    _ exception: NSException, now: Int, startMs: Int?, state: [String: Any]?
  ) -> ([String: Any], Int?) {
    let pid = Int(getpid())
    let addresses = exception.callStackReturnAddresses.prefix(Self.maxFrames).map { $0.uintValue }
    var record: [String: Any] = [
      "type": "ns_exception",
      "v": 1,
      "pid": pid,
      "timestamp": now,
      "main_thread": Thread.isMainThread,
      "thread": Thread.isMainThread ? "main" : Self.cap(Thread.current.name ?? "", 64),
      "exception": [
        "name": Self.cap(exception.name.rawValue, 256),
        "reason": Self.cap(exception.reason ?? "", 4096),
        "user_info_keys": (exception.userInfo?.keys.compactMap { $0.base as? String } ?? [])
          .prefix(16).map { Self.cap($0, 64) },
      ],
      "call_stack_symbols": exception.callStackSymbols.prefix(Self.maxFrames).map { Self.cap($0, 512) },
      "call_stack_return_addresses": addresses.map { Int(bitPattern: $0) },
      "binary_images": Self.binaryImages(containing: addresses),
      "os_version": ProcessInfo.processInfo.operatingSystemVersionString,
    ]
    Self.addAppVersion(&record)
    if let executable = Self.executableName { record["executable"] = executable }
    var uptime: Int?
    if let startMs {
      uptime = max(0, now - startMs)
      record["uptime_ms"] = uptime
    }
    if let state { record["process_state"] = state }
    return (record, uptime)
  }

  /// The loaded images that contain one of [addresses], plus the main
  /// executable and the Flutter/Dart frameworks: name, `LC_UUID`, load
  /// address, `__TEXT` size, slide and arch, so `atos -l` works offline.
  private static func binaryImages(containing addresses: [UInt]) -> [[String: Any]] {
    var out: [[String: Any]] = []
    let executable = executableName
    for index in 0..<_dyld_image_count() {
      guard let header = _dyld_get_image_header(index) else { continue }
      let raw = UnsafeRawPointer(header)
      let magic = raw.load(as: UInt32.self)
      guard magic == UInt32(MH_MAGIC_64) else { continue }
      let mach = raw.load(as: mach_header_64.self)
      let slide = _dyld_get_image_vmaddr_slide(index)
      var uuid: String?
      var textSize: UInt = 0
      var command = raw.advanced(by: MemoryLayout<mach_header_64>.size)
      for _ in 0..<mach.ncmds {
        let load = command.loadUnaligned(as: load_command.self)
        if load.cmd == UInt32(LC_UUID) {
          let value = command.loadUnaligned(as: uuid_command.self)
          uuid = UUID(uuid: value.uuid).uuidString
        } else if load.cmd == UInt32(LC_SEGMENT_64) {
          let segment = command.loadUnaligned(as: segment_command_64.self)
          let isText = withUnsafeBytes(of: segment.segname) { bytes in
            bytes.count > 6 && bytes.starts(with: "__TEXT".utf8) && bytes[6] == 0
          }
          if isText { textSize = UInt(segment.vmsize) }
        }
        guard load.cmdsize > 0 else { break }
        command = command.advanced(by: Int(load.cmdsize))
      }
      let start = UInt(bitPattern: raw)
      let end = start &+ textSize
      let name = _dyld_get_image_name(index).map { (String(cString: $0) as NSString).lastPathComponent } ?? "?"
      let wanted =
        name == executable || name == "App" || name == "Flutter" || name == "FlutterMacOS"
        || addresses.contains { $0 >= start && $0 < end }
      guard wanted else { continue }
      var image: [String: Any] = [
        "name": cap(name, 128),
        "load_address": Int(bitPattern: start),
        "size": Int(bitPattern: textSize),
        "slide": slide,
        "arch": arch(cpuType: mach.cputype, subtype: mach.cpusubtype),
      ]
      if let uuid { image["uuid"] = uuid }
      out.append(image)
      if out.count >= 64 { break }
    }
    return out
  }

  private static func arch(cpuType: cpu_type_t, subtype: cpu_subtype_t) -> String {
    switch UInt32(bitPattern: cpuType) {
    case 0x0100_000C: return (UInt32(bitPattern: subtype) & 0x00FF_FFFF) == 2 ? "arm64e" : "arm64"
    case 0x0100_0007: return "x86_64"
    default: return "cpu_\(cpuType)"
    }
  }

  // MARK: - MetricKit

  /// One diagnostic payload: the raw `jsonRepresentation()` as delivered,
  /// wrapped with the payload's time range and each diagnostic's typed
  /// version, build and pid (the JSON key names are Apple's to change).
  /// Deduplicated by its hash, also after Dart acknowledged it.
  @available(iOS 14.0, macOS 12.0, *)
  fileprivate func persistDiagnostics(_ payloads: [MXDiagnosticPayload]) {
    ioLock.lock()
    defer { ioLock.unlock() }
    var state = loadState()
    var changed = false
    for payload in payloads where persistDiagnostic(payload, state: &state) {
      changed = true
    }
    if changed { saveState(state) }
  }

  @available(iOS 14.0, macOS 12.0, *)
  fileprivate func persistMetrics(_ payloads: [MXMetricPayload]) {
    ioLock.lock()
    defer { ioLock.unlock() }
    var state = loadState()
    var changed = false
    for payload in payloads where persistMetric(payload, state: &state) {
      changed = true
    }
    if changed { saveState(state) }
  }

  /// With `ioLock` held. Returns whether [state] changed.
  @available(iOS 14.0, macOS 12.0, *)
  private func persistDiagnostic(_ payload: MXDiagnosticPayload, state: inout NativeState) -> Bool {
    let raw = payload.jsonRepresentation()
    let hash = Self.payloadHash(raw)
    guard !state.seen.contains(hash), let inbox = inbox() else { return false }
    let url = inbox.appendingPathComponent("mx-\(hash).json")
    if FileManager.default.fileExists(atPath: url.path) {
      state.markSeen(hash)
      return true
    }
    var meta: [String: Any] = [
      "crash": (payload.crashDiagnostics ?? []).map(Self.describeCrash),
      "hang": (payload.hangDiagnostics ?? []).map(Self.describe),
      "cpu": (payload.cpuExceptionDiagnostics ?? []).map(Self.describe),
      "disk": (payload.diskWriteExceptionDiagnostics ?? []).map(Self.describe),
    ]
    #if os(iOS)
    if #available(iOS 16.0, *) {
      meta["launch"] = (payload.appLaunchDiagnostics ?? []).map(Self.describe)
    }
    #endif
    var header: [String: Any] = [
      "type": "mx_diagnostic",
      "v": 1,
      "hash": hash,
      "begin_ms": Self.ms(payload.timeStampBegin),
      "end_ms": Self.ms(payload.timeStampEnd),
      "received_ms": Self.nowMs(),
      "payload_bytes": raw.count,
      "meta": meta,
    ]
    if let executable = Self.executableName { header["executable"] = executable }
    let first = raw.first { $0 != 0x20 && $0 != 0x0A && $0 != 0x0D && $0 != 0x09 }
    let keep = raw.count <= Self.maxPayloadBytes && first == 0x7B
    if !keep { header["payload_dropped"] = raw.count > Self.maxPayloadBytes ? "too_large" : "not_json" }
    guard JSONSerialization.isValidJSONObject(header),
      var data = try? JSONSerialization.data(withJSONObject: header)
    else {
      addStat(&state, "native_write_failures")
      return true
    }
    if keep, data.last == 0x7D {
      // `{…header…, "payload": <raw>}`: the payload bytes are written as
      // delivered, never re-encoded through Foundation collections.
      data.removeLast()
      data.append(contentsOf: Array(",\"payload\":".utf8))
      data.append(raw)
      data.append(0x7D)
    }
    do {
      try data.write(to: url, options: .atomic)
      state.markSeen(hash)
    } catch {
      addStat(&state, "native_write_failures")
    }
    return true
  }

  /// A metric payload: only the app exit counts (a daily aggregate for the
  /// heartbeat's `exit_counts`, never events), in Apple's JSON key names.
  @available(iOS 14.0, macOS 12.0, *)
  private func persistMetric(_ payload: MXMetricPayload, state: inout NativeState) -> Bool {
    guard let exits = payload.applicationExitMetrics else { return false }
    let hash = Self.payloadHash(payload.jsonRepresentation())
    guard !state.seen.contains(hash), let inbox = inbox() else { return false }
    let fg = exits.foregroundExitData
    let bg = exits.backgroundExitData
    var record: [String: Any] = [
      "type": "mx_metric",
      "v": 1,
      "hash": hash,
      "begin_ms": Self.ms(payload.timeStampBegin),
      "end_ms": Self.ms(payload.timeStampEnd),
      "app_version": payload.latestApplicationVersion,
      "multiple_versions": payload.includesMultipleApplicationVersions,
      "applicationExitMetrics": [
        "foregroundExitData": [
          "cumulativeNormalAppExitCount": fg.cumulativeNormalAppExitCount,
          "cumulativeMemoryResourceLimitExitCount": fg.cumulativeMemoryResourceLimitExitCount,
          "cumulativeBadAccessExitCount": fg.cumulativeBadAccessExitCount,
          "cumulativeAbnormalExitCount": fg.cumulativeAbnormalExitCount,
          "cumulativeIllegalInstructionExitCount": fg.cumulativeIllegalInstructionExitCount,
          "cumulativeAppWatchdogExitCount": fg.cumulativeAppWatchdogExitCount,
        ],
        "backgroundExitData": [
          "cumulativeNormalAppExitCount": bg.cumulativeNormalAppExitCount,
          "cumulativeMemoryResourceLimitExitCount": bg.cumulativeMemoryResourceLimitExitCount,
          "cumulativeCPUResourceLimitExitCount": bg.cumulativeCPUResourceLimitExitCount,
          "cumulativeMemoryPressureExitCount": bg.cumulativeMemoryPressureExitCount,
          "cumulativeBadAccessExitCount": bg.cumulativeBadAccessExitCount,
          "cumulativeAbnormalExitCount": bg.cumulativeAbnormalExitCount,
          "cumulativeIllegalInstructionExitCount": bg.cumulativeIllegalInstructionExitCount,
          "cumulativeAppWatchdogExitCount": bg.cumulativeAppWatchdogExitCount,
          "cumulativeSuspendedWithLockedFileExitCount": bg.cumulativeSuspendedWithLockedFileExitCount,
          "cumulativeBackgroundTaskAssertionTimeoutExitCount":
            bg.cumulativeBackgroundTaskAssertionTimeoutExitCount,
        ],
      ],
    ]
    if let build = payload.metaData?.applicationBuildVersion { record["app_build"] = build }
    guard JSONSerialization.isValidJSONObject(record),
      let data = try? JSONSerialization.data(withJSONObject: record)
    else {
      addStat(&state, "native_write_failures")
      return true
    }
    do {
      try data.write(to: inbox.appendingPathComponent("mxm-\(hash).json"), options: .atomic)
      state.markSeen(hash)
    } catch {
      addStat(&state, "native_write_failures")
    }
    return true
  }

  @available(iOS 14.0, macOS 12.0, *)
  private static func describe(_ diagnostic: MXDiagnostic) -> [String: Any] {
    let meta = diagnostic.metaData
    var out: [String: Any] = [
      "app_version": diagnostic.applicationVersion,
      "app_build": meta.applicationBuildVersion,
      "os_version": meta.osVersion,
      "device_type": meta.deviceType,
      "arch": meta.platformArchitecture,
    ]
    if #available(iOS 17.0, macOS 14.0, *) {
      out["pid"] = Int(meta.pid)
      out["testflight"] = meta.isTestFlightApp
    }
    if let hang = diagnostic as? MXHangDiagnostic {
      out["hang_ms"] = Int(hang.hangDuration.converted(to: .milliseconds).value)
    }
    return out
  }

  @available(iOS 14.0, macOS 12.0, *)
  private static func describeCrash(_ crash: MXCrashDiagnostic) -> [String: Any] {
    var out = describe(crash)
    if let value = crash.exceptionType { out["exception_type"] = value.intValue }
    if let value = crash.exceptionCode { out["exception_code"] = value.intValue }
    if let value = crash.signal { out["signal"] = value.intValue }
    if let value = crash.terminationReason { out["termination_reason"] = cap(value, 1024) }
    if #available(iOS 17.0, macOS 14.0, *), let reason = crash.exceptionReason {
      out["exception_reason"] = [
        "exception_name": cap(reason.exceptionName, 256),
        "composed_message": cap(reason.composedMessage, 4096),
        "class_name": cap(reason.className, 256),
        "exception_type": cap(reason.exceptionType, 256),
      ]
    }
    return out
  }

  private static func hashPrefix(_ data: Data) -> String {
    SHA256.hash(data: data).prefix(8).map { String(format: "%02x", $0) }.joined()
  }

  /// The dedupe key of a payload: the hash of its JSON with sorted keys, so
  /// the same payload from the callback and from `past…Payloads` matches
  /// even if Foundation orders its keys differently. The parsed object is
  /// only re-encoded, never cast to Swift types (no NSNull bridging).
  private static func payloadHash(_ raw: Data) -> String {
    guard let object = try? JSONSerialization.jsonObject(with: raw),
      JSONSerialization.isValidJSONObject(object),
      let canonical = try? JSONSerialization.data(withJSONObject: object, options: [.sortedKeys])
    else { return hashPrefix(raw) }
    return hashPrefix(canonical)
  }

  /// Every past payload counts as seen: FOSS without consent (principle 6).
  private func markPastPayloadsSeen(_ state: inout NativeState) {
    if #available(iOS 14.0, macOS 12.0, *) {
      for payload in MXMetricManager.shared.pastDiagnosticPayloads {
        state.markSeen(Self.payloadHash(payload.jsonRepresentation()))
      }
      for payload in MXMetricManager.shared.pastPayloads where payload.applicationExitMetrics != nil {
        state.markSeen(Self.payloadHash(payload.jsonRepresentation()))
      }
    }
  }

  // MARK: - Handled failures (D12)

  /// One record for an approved native handled-failure site. Sends the
  /// error's domain, code and type; its message goes through the Dart
  /// scrubber like every native string. At most 20 per process.
  func recordHandled(_ reason: String, _ error: Error? = nil) {
    let now = Self.nowMs()
    let main = Thread.isMainThread
    let threadName = main ? "main" : Self.cap(Thread.current.name ?? "", 64)
    var exception: [String: Any]?
    var extra: [String: Any] = [:]
    if let error {
      let value = error as NSError
      exception = ["type": Self.cap(value.domain, 128), "message": Self.cap(value.localizedDescription, 1000)]
      extra = [
        "domain": Self.cap(value.domain, 128),
        "code": value.code,
        "error_type": Self.cap(String(describing: type(of: error)), 128),
      ]
    }
    memoryLock.lock()
    guard handledCount < Self.maxHandledPerProcess else {
      memoryLock.unlock()
      return
    }
    handledCount += 1
    let sequence = handledCount
    let startMs = processStartMs
    let state = processStateSummary()
    memoryLock.unlock()
    let pid = Int(getpid())
    var record: [String: Any] = [
      "type": "handled",
      "v": 1,
      "pid": pid,
      "timestamp": now,
      "tag": Self.cap(reason, 64),
      "main_thread": main,
      "thread": threadName,
      "extra": extra,
    ]
    if let exception { record["exception"] = exception }
    if let startMs { record["uptime_ms"] = max(0, now - startMs) }
    if let state { record["process_state"] = state }
    Self.addAppVersion(&record)
    guard JSONSerialization.isValidJSONObject(record),
      let data = try? JSONSerialization.data(withJSONObject: record)
    else { return }
    queue.async { [self] in
      ioLock.lock()
      defer { ioLock.unlock() }
      guard let inbox = inbox() else { return }
      do {
        try data.write(to: inbox.appendingPathComponent("handled-\(pid)-\(now)-n\(sequence).json"), options: .atomic)
      } catch {
        var state = loadState()
        addStat(&state, "native_write_failures")
        saveState(state)
      }
    }
  }

  /// A pipeline statistic (`native_state.json`, sent with the next batch),
  /// for an expected failure that is counted instead of reported.
  func countStat(_ name: String) {
    queue.async { [self] in
      ioLock.lock()
      defer { ioLock.unlock() }
      var state = loadState()
      addStat(&state, name)
      saveState(state)
    }
  }

  #if os(iOS)
  /// Site 1 (`ios_bg_submit_failed`). `unavailable` (Background App Refresh
  /// off, or the simulator) is expected on every activation: counted as
  /// `bg_submit_unavailable`. Every other code is reported.
  func recordBackgroundSubmitFailed(_ error: Error) {
    let value = error as NSError
    if value.domain == BGTaskScheduler.errorDomain && value.code == BGTaskScheduler.Error.Code.unavailable.rawValue {
      countStat("bg_submit_unavailable")
    } else {
      recordHandled("ios_bg_submit_failed", error)
    }
  }
  #endif

  // MARK: - Channel

  /// `com.aw.huda/diagnostics`, the same API as Android: `collectPending`,
  /// `ack`, `discardPending`, `setProcessState`, `crashLoopHint`,
  /// `processInfo`, `deviceSnapshot`, plus `excludeFromBackup`. Work runs on
  /// the utility queue; replies go back on the main thread.
  static func register(messenger: FlutterBinaryMessenger) -> FlutterMethodChannel {
    let channel = FlutterMethodChannel(name: channelName, binaryMessenger: messenger)
    shared.start()
    shared.verifyChain()
    channel.setMethodCallHandler { call, result in
      let method = call.method
      // Plain JSON-like values and Flutter's reply block, handed from the
      // main thread to the utility queue and back, one owner at a time.
      let arguments = Unchecked(call.arguments as? [String: Any])
      let reply = Unchecked(result)
      #if os(iOS) && HUDA_LAB
      if method == "labRunIPhoneJetsam" || method == "labStopIPhoneJetsam" {
        let fromLaunch = arguments.value?["fromLaunch"] as? Bool == true
        DispatchQueue.main.async {
          if method == "labRunIPhoneJetsam" {
            shared.runIPhoneJetsam(fromLaunch: fromLaunch, result: reply.value)
          } else {
            if shared.jetsamFromLaunch == fromLaunch { shared.stopIPhoneJetsam("Allocation stopped") }
            reply.value(nil)
          }
        }
        return
      }
      #endif
      shared.queue.async {
        let answer = Unchecked(shared.answer(method, arguments.value))
        DispatchQueue.main.async { reply.value(answer.value) }
      }
    }
    return channel
  }

  private func answer(_ method: String, _ arguments: [String: Any]?) -> Any? {
    switch method {
    case "collectPending": return collectPending()
    case "ack": return ack(arguments)
    case "discardPending": return discardPending()
    case "setProcessState": return setProcessState(arguments)
    case "crashLoopHint": return crashLoopHint()
    case "processInfo": return processInfo()
    case "deviceSnapshot": return deviceSnapshot()
    case "excludeFromBackup": return excludeFromBackupPath(arguments?["path"] as? String)
    #if os(iOS) && HUDA_LAB
    case "labIPhoneJetsamDelay":
      let args = ProcessInfo.processInfo.arguments
      guard Self.isIPhoneJetsamLab,
        let index = args.firstIndex(of: "-hudaLabJetsamDelay"), index + 1 < args.count,
        let seconds = Int(args[index + 1]), (1...60).contains(seconds)
      else { return nil }
      NSLog("HUDA_LAB iPhone jetsam launch argument accepted (%d seconds)", Int32(seconds))
      return NSNumber(value: seconds)
    #endif
    #if HUDA_LAB
    case "labTrigger":
      let mode = arguments?["mode"] as? String ?? ""
      DispatchQueue.main.async { _ = Self.labTrigger(mode) }
      return true
    #endif
    default: return Self.notImplemented
    }
  }

  /// Flutter's `FlutterMethodNotImplemented` (a C global, so read once).
  nonisolated(unsafe) private static let notImplemented: Any = FlutterMethodNotImplemented

  private func collectPending() -> [String: Any] {
    verifyChain()
    ioLock.lock()
    defer { ioLock.unlock() }
    var state = loadState()
    let evicted = enforceCaps()
    if evicted > 0 { addStat(&state, "native_evicted", evicted) }
    memoryLock.lock()
    let replaced = handlerReplaced
    handlerReplaced = 0
    let dropped = caughtDropped
    caughtDropped = 0
    memoryLock.unlock()
    if replaced > 0 { addStat(&state, "handler_replaced", replaced) }
    if dropped > 0 { addStat(&state, "appkit_caught_dropped", dropped) }
    if evicted > 0 || replaced > 0 || dropped > 0 { saveState(state) }
    var records: [[String: Any]] = []
    // MetricKit filenames contain a payload hash, without a PID or time range.
    // Remember when the inventory first became incomplete across collections.
    let now = Self.nowMs()
    let since = min(state.incompleteDiagnosticsSince ?? now, now)
    var incompleteDiagnostics = false
    // A filename still identifies a possibly related exception on a transient
    // read failure. Other processes and other MetricKit windows can drain.
    func noteUnread(_ name: String) {
      if name.hasPrefix("mx-") {
        incompleteDiagnostics = true
      } else if var hint = Self.exceptionHint(name) {
        hint["retry_nsx"] = true
        records.append(hint)
      }
    }
    for entry in inboxEntries(onUnread: noteUnread) {
      if entry.size > Self.maxReadBytes {
        // Can never be read: Dart acknowledges it and counts a parse failure.
        records.append(["file": entry.name, "reason": "too_large"])
        continue
      }
      // An I/O error leaves the file for the next collect.
      guard let data = try? Data(contentsOf: entry.url) else {
        noteUnread(entry.name)
        continue
      }
      if let text = String(data: data, encoding: .utf8) {
        records.append(["file": entry.name, "json": text])
      } else {
        records.append(["file": entry.name, "reason": "not_utf8"])
      }
    }
    let incompleteSince = incompleteDiagnostics ? since : nil
    if state.incompleteDiagnosticsSince != incompleteSince {
      state.incompleteDiagnosticsSince = incompleteSince
      saveState(state)
    }
    var result: [String: Any] = [
      "records": records,
      "exit_counts": [String: Int](),
      "count_batch": state.countBatch,
      "stats": state.stats,
      "process_states": state.history,
    ]
    if let incompleteSince { result["incomplete_diagnostics_since_ms"] = incompleteSince }
    return result
  }

  private func ack(_ arguments: [String: Any]?) -> Bool {
    let files = (arguments?["files"] as? [Any])?.compactMap { $0 as? String } ?? []
    let counts = Self.intMap(arguments?["exit_counts"])
    let stats = Self.intMap(arguments?["stats"])
    let batch = arguments?["count_batch"] as? Int
    ioLock.lock()
    defer { ioLock.unlock() }
    deleteInbox(files)
    var state = loadState()
    // Counts and stats are one batch: only the current batch is subtracted,
    // and then the next one starts.
    if batch == state.countBatch && (!counts.isEmpty || !stats.isEmpty) {
      for (name, amount) in stats {
        let left = (state.stats[name] ?? 0) - amount
        state.stats[name] = left > 0 ? left : nil
      }
      state.countBatch += 1
      saveState(state)
    }
    return true
  }

  private func discardPending() -> Bool {
    ioLock.lock()
    defer { ioLock.unlock() }
    deleteInbox(inboxEntries().map(\.name))
    var state = loadState()
    state.stats = [:]
    state.incompleteDiagnosticsSince = nil
    state.countBatch += 1
    markPastPayloadsSeen(&state)
    saveState(state)
    memoryLock.lock()
    handlerReplaced = 0
    caughtDropped = 0
    memoryLock.unlock()
    return true
  }

  private func setProcessState(_ arguments: [String: Any]?) -> Int {
    memoryLock.lock()
    sessionId = (arguments?["session_id"] as? String).map { Self.cap($0, 64) }
    foreground = arguments?["foreground"] as? Bool ?? false
    route = (arguments?["route"] as? String).map { Self.cap($0, 200) }
    stateUpdatedMs = Self.nowMs()
    memoryLock.unlock()
    ioLock.lock()
    defer { ioLock.unlock() }
    return writeProcessStateFile()
  }

  /// The crash-loop hint: NSException records, from their file names.
  private func crashLoopHint() -> [[String: Any]] {
    ioLock.lock()
    let entries = inboxEntries()
    ioLock.unlock()
    return entries.compactMap { Self.exceptionHint($0.name) }
  }

  private static func exceptionHint(_ name: String) -> [String: Any]? {
    guard name.hasPrefix("nsx-") else { return nil }
    let parts = name.dropLast(5).split(separator: "-")
    guard parts.count >= 3, let pid = Int(parts[1]), let timestamp = Int(parts[2]) else { return nil }
    var hint: [String: Any] = ["file": name, "type": "nsx", "pid": pid, "timestamp": timestamp]
    if parts.count >= 4, parts[3].hasPrefix("u"), let uptime = Int(parts[3].dropFirst()) {
      hint["uptime_ms"] = uptime
    }
    return hint
  }

  private func processInfo() -> [String: Any] {
    var out: [String: Any] = [:]
    if let boot = Self.bootTimeMs() { out["boot_time_ms"] = boot }
    if let traced = Self.debuggerAttached() { out["debugger_attached"] = traced }
    memoryLock.lock()
    let startMs = processStartMs
    memoryLock.unlock()
    if let startMs { out["uptime_ms"] = max(0, Self.nowMs() - startMs) }
    return out
  }

  #if os(iOS) && !targetEnvironment(simulator)
  // A device list in the signed profile identifies development and ad hoc
  // builds. An App Store distribution profile has no device list. If the
  // profile format is unrecognized, keep the receipt-based classification.
  private static let isDeviceProvisioned: Bool = {
    let url = Bundle.main.bundleURL.appendingPathComponent("embedded.mobileprovision")
    guard let profile = try? Data(contentsOf: url, options: .mappedIfSafe) else { return false }
    return profile.range(of: Data("<key>ProvisionedDevices</key>".utf8)) != nil
  }()
  #endif

  private func deviceSnapshot() -> [String: Any] {
    let info = ProcessInfo.processInfo
    var out: [String: Any] = [
      "mem_total_mb": Int(info.physicalMemory / (1024 * 1024)),
      "thermal": Self.thermalName(info.thermalState),
    ]
    if #available(macOS 12.0, *) { out["power_save"] = info.isLowPowerModeEnabled }
    if let osBuild = Self.sysctlString("kern.osversion") { out["os_build"] = osBuild }
    if let boot = Self.bootTimeMs() { out["boot_time_ms"] = boot }
    if let traced = Self.debuggerAttached() { out["debugger_attached"] = traced }
    if let values = try? URL(fileURLWithPath: NSHomeDirectory()).resourceValues(forKeys: [
      .volumeAvailableCapacityForImportantUsageKey
    ]), let free = values.volumeAvailableCapacityForImportantUsage {
      out["disk_free_mb"] = Int(free / (1024 * 1024))
    }
    #if os(iOS)
    out["mem_avail_mb"] = Int(os_proc_available_memory() / (1024 * 1024))
    #if targetEnvironment(simulator)
    if let model = info.environment["SIMULATOR_MODEL_IDENTIFIER"] { out["model_identifier"] = model }
    out["distribution"] = "simulator"
    #else
    if let model = Self.sysctlString("hw.machine") { out["model_identifier"] = model }
    // A local build's receipt URL can have the same name as TestFlight's.
    if Self.isDeviceProvisioned {
      out["distribution"] = "direct"
    } else {
      switch Bundle.main.appStoreReceiptURL?.lastPathComponent {
      case "sandboxReceipt": out["distribution"] = "sandbox"
      case "receipt": out["distribution"] = "appstore"
      default: break
      }
    }
    #endif
    #else
    if let model = Self.sysctlString("hw.model") { out["model_identifier"] = model }
    if let translated = Self.sysctlInt32("sysctl.proc_translated") { out["rosetta"] = translated == 1 }
    if let available = Self.macAvailableMemoryMb() { out["mem_avail_mb"] = available }
    // On macOS the URL always names `Contents/_MASReceipt/receipt`; only a
    // store install has the file.
    if let receipt = Bundle.main.appStoreReceiptURL, FileManager.default.fileExists(atPath: receipt.path) {
      out["distribution"] = receipt.lastPathComponent == "sandboxReceipt" ? "sandbox" : "macappstore"
    } else {
      out["distribution"] = "direct"
    }
    #endif
    return out
  }

  /// Only the Dart diagnostics directory (or something inside it).
  private func excludeFromBackupPath(_ path: String?) -> Bool {
    guard let path, let directory = Self.directory else { return false }
    let target = URL(fileURLWithPath: path).standardizedFileURL.resolvingSymlinksInPath()
    let root = directory.standardizedFileURL.resolvingSymlinksInPath()
    guard target.path == root.path || target.path.hasPrefix(root.path + "/") else { return false }
    return Self.excludeFromBackup(target)
  }

  // MARK: - Inbox

  private struct InboxEntry {
    let name: String
    let url: URL
    let size: Int
    let modified: Date
  }

  /// Our inbox files (by name grammar), oldest first. `ioLock` held.
  private func inboxEntries(onUnread: ((String) -> Void)? = nil) -> [InboxEntry] {
    guard let inbox = Self.inboxURL else { return [] }
    let keys: [URLResourceKey] = [.fileSizeKey, .contentModificationDateKey, .isRegularFileKey]
    guard
      let urls = try? FileManager.default.contentsOfDirectory(
        at: inbox, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles])
    else { return [] }
    var out: [InboxEntry] = []
    for url in urls {
      let name = url.lastPathComponent
      guard Self.isInboxName(name) else { continue }
      guard let values = try? url.resourceValues(forKeys: Set(keys)) else {
        onUnread?(name)
        continue
      }
      guard let regular = values.isRegularFile else {
        onUnread?(name)
        continue
      }
      guard regular else { continue }
      out.append(
        InboxEntry(
          name: name, url: url, size: values.fileSize ?? 0,
          modified: values.contentModificationDate ?? .distantPast))
    }
    return out.sorted { $0.modified == $1.modified ? $0.name < $1.name : $0.modified < $1.modified }
  }

  /// Deletes the named inbox files (our grammar only, never a path).
  private func deleteInbox(_ names: [String]) {
    guard let inbox = Self.inboxURL else { return }
    for name in names where Self.isInboxName(name) {
      try? FileManager.default.removeItem(at: inbox.appendingPathComponent(name))
    }
  }

  /// At most 50 files and 2 MB (plan section 4.5): handled records go first,
  /// then the oldest. Returns how many were evicted. `ioLock` held.
  private func enforceCaps() -> Int {
    let entries = inboxEntries()
    var count = entries.count
    var bytes = entries.reduce(0) { $0 + $1.size }
    guard count > Self.maxInboxFiles || bytes > Self.maxInboxBytes else { return 0 }
    let order = entries.sorted { lhs, rhs in
      let left = lhs.name.hasPrefix("handled-") ? 0 : 1
      let right = rhs.name.hasPrefix("handled-") ? 0 : 1
      return left == right ? lhs.modified < rhs.modified : left < right
    }
    var evicted = 0
    for entry in order {
      if count <= Self.maxInboxFiles && bytes <= Self.maxInboxBytes { break }
      if (try? FileManager.default.removeItem(at: entry.url)) != nil {
        evicted += 1
        count -= 1
        bytes -= entry.size
      }
    }
    return evicted
  }

  // MARK: - State

  private struct NativeState {
    var countBatch: Int
    var incompleteDiagnosticsSince: Int?
    var stats: [String: Int] = [:]
    var seen: [String] = []
    var history: [[String: Any]] = []

    mutating func markSeen(_ hash: String) {
      guard !seen.contains(hash) else { return }
      seen.append(hash)
      if seen.count > HudaDiagnostics.maxSeen { seen.removeFirst(seen.count - HudaDiagnostics.maxSeen) }
    }

    mutating func addHistory(_ entry: [String: Any]) {
      let pid = entry["pid"] as? Int
      let started = entry["started_ms"] as? Int
      history.removeAll { ($0["pid"] as? Int) == pid && ($0["started_ms"] as? Int) == started }
      history.append(entry)
      if history.count > HudaDiagnostics.maxHistory {
        history.removeFirst(history.count - HudaDiagnostics.maxHistory)
      }
    }
  }

  private static let statPattern = try? NSRegularExpression(pattern: "^[A-Za-z0-9_]{1,48}$")

  private func addStat(_ state: inout NativeState, _ name: String, _ by: Int = 1) {
    guard by > 0 else { return }
    state.stats[name] = min((state.stats[name] ?? 0) + by, Int(Int32.max))
  }

  /// `ioLock` held. A missing or unreadable file starts a new state whose
  /// batch is the wall clock, so it can't repeat a batch Dart remembers.
  private func loadState() -> NativeState {
    var state = NativeState(countBatch: Self.nowMs())
    guard let object = readJSONObject(Self.stateURL) else { return state }
    if let batch = object["count_batch"] as? Int, batch > 0 { state.countBatch = batch }
    if let since = object["incomplete_diagnostics_since"] as? Int, since >= 0 {
      state.incompleteDiagnosticsSince = since
    }
    if let stats = object["stats"] as? [String: Any] {
      for (name, value) in stats {
        guard let amount = value as? Int, amount > 0, Self.matches(Self.statPattern, name) else { continue }
        state.stats[name] = amount
      }
    }
    if let seen = object["seen"] as? [Any] {
      state.seen = Array(seen.compactMap { $0 as? String }.suffix(Self.maxSeen))
    }
    if let history = object["history"] as? [Any] {
      state.history = Array(history.compactMap { ($0 as? [String: Any]).map(Self.plainValues) }.suffix(Self.maxHistory))
    }
    return state
  }

  /// `ioLock` held.
  private func saveState(_ state: NativeState) {
    guard let url = Self.stateURL, inbox() != nil else { return }
    var object: [String: Any] = [
      "v": 1,
      "count_batch": state.countBatch,
      "stats": state.stats,
      "seen": state.seen,
      "history": state.history,
    ]
    if let since = state.incompleteDiagnosticsSince { object["incomplete_diagnostics_since"] = since }
    guard JSONSerialization.isValidJSONObject(object),
      let data = try? JSONSerialization.data(withJSONObject: object)
    else { return }
    try? data.write(to: url, options: .atomic)
  }

  /// A JSON object from [url], or `nil`. Explicit type checks only.
  private func readJSONObject(_ url: URL?) -> [String: Any]? {
    guard let url, let data = try? Data(contentsOf: url), data.count <= 262_144,
      let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
    else { return nil }
    return object
  }

  /// Keeps only strings, booleans and integers (drops `NSNull` and the rest),
  /// so nothing that went through Foundation collections bridges NSNull.
  private static func plainValues(_ object: [String: Any]) -> [String: Any] {
    var out: [String: Any] = [:]
    for (key, value) in object {
      if let number = value as? NSNumber {
        if CFGetTypeID(number) == CFBooleanGetTypeID() {
          out[key] = number.boolValue
        } else {
          out[key] = number.intValue
        }
      } else if let text = value as? String {
        out[key] = cap(text, 256)
      }
    }
    return out
  }

  /// With `memoryLock` held: the summary Dart named (session, route,
  /// foreground, build), or `nil` before the first `setProcessState`.
  private func processStateSummary() -> [String: Any]? {
    guard let sessionId else { return nil }
    var out: [String: Any] = ["session_id": sessionId, "foreground": foreground]
    if let route { out["route"] = route }
    if let build = Self.buildNumber { out["build"] = build }
    return out
  }

  /// `ioLock` held. Returns the bytes written.
  @discardableResult
  private func writeProcessStateFile() -> Int {
    memoryLock.lock()
    var object: [String: Any] = ["v": 1, "pid": Int(getpid()), "foreground": foreground, "clean_exit": cleanExit]
    if let sessionId { object["session_id"] = sessionId }
    if let route { object["route"] = route }
    if let processStartMs { object["started_ms"] = processStartMs }
    object["updated_ms"] = stateUpdatedMs ?? Self.nowMs()
    memoryLock.unlock()
    if let build = Self.buildNumber { object["build"] = build }
    if let version = Self.versionName { object["version"] = version }
    guard let url = Self.processStateURL, inbox() != nil, JSONSerialization.isValidJSONObject(object),
      let data = try? JSONSerialization.data(withJSONObject: object)
    else { return 0 }
    do {
      try data.write(to: url, options: .atomic)
      return data.count
    } catch {
      return 0
    }
  }

  // MARK: - Small helpers

  private static let versionName = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
  private static let buildNumber = (Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String)
    .flatMap { Int($0) }
  private static let executableName = Bundle.main.executableURL?.lastPathComponent

  private static func addAppVersion(_ record: inout [String: Any]) {
    if let versionName { record["version_name"] = versionName }
    if let buildNumber { record["version_code"] = buildNumber }
  }

  private static func nowMs() -> Int { ms(Date()) }
  private static func ms(_ date: Date) -> Int { Int((date.timeIntervalSince1970 * 1000).rounded()) }

  private static func cap(_ text: String, _ limit: Int) -> String {
    text.count <= limit ? text : String(text.prefix(limit))
  }

  private static func matches(_ pattern: NSRegularExpression?, _ text: String) -> Bool {
    guard let pattern else { return false }
    return pattern.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) != nil
  }

  private static func intMap(_ value: Any?) -> [String: Int] {
    guard let map = value as? [String: Any] else { return [:] }
    var out: [String: Int] = [:]
    for (name, raw) in map {
      if let amount = raw as? Int, amount > 0 { out[name] = amount }
    }
    return out
  }

  private static func thermalName(_ state: ProcessInfo.ThermalState) -> String {
    switch state {
    case .nominal: return "nominal"
    case .fair: return "fair"
    case .serious: return "serious"
    case .critical: return "critical"
    @unknown default: return "unknown"
    }
  }

  private static func sysctlString(_ name: String) -> String? {
    var size = 0
    guard sysctlbyname(name, nil, &size, nil, 0) == 0, size > 0, size < 4096 else { return nil }
    var buffer = [UInt8](repeating: 0, count: size)
    guard sysctlbyname(name, &buffer, &size, nil, 0) == 0 else { return nil }
    let text = String(decoding: buffer.prefix { $0 != 0 }, as: UTF8.self)
    return text.isEmpty ? nil : text
  }

  private static func sysctlInt32(_ name: String) -> Int32? {
    var value: Int32 = 0
    var size = MemoryLayout<Int32>.size
    guard sysctlbyname(name, &value, &size, nil, 0) == 0 else { return nil }
    return value
  }

  /// `kern.boottime`, for the unclean-exit heuristic's reboot check.
  static func bootTimeMs() -> Int? {
    var mib: [Int32] = [CTL_KERN, KERN_BOOTTIME]
    var value = timeval()
    var size = MemoryLayout<timeval>.size
    guard sysctl(&mib, 2, &value, &size, nil, 0) == 0, value.tv_sec > 0 else { return nil }
    return Int(value.tv_sec) * 1000 + Int(value.tv_usec) / 1000
  }

  private static func processRecord() -> kinfo_proc? {
    var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, getpid()]
    var info = kinfo_proc()
    var size = MemoryLayout<kinfo_proc>.stride
    guard sysctl(&mib, 4, &info, &size, nil, 0) == 0, size > 0 else { return nil }
    return info
  }

  /// `P_TRACED`: a debugger is attached (it intercepts crashes).
  static func debuggerAttached() -> Bool? {
    guard let info = processRecord() else { return nil }
    return (info.kp_proc.p_flag & P_TRACED) != 0
  }

  private static func processStartMs() -> Int? {
    guard let info = processRecord() else { return nil }
    let start = info.kp_proc.p_un.__p_starttime
    guard start.tv_sec > 0 else { return nil }
    return Int(start.tv_sec) * 1000 + Int(start.tv_usec) / 1000
  }

  #if os(macOS)
  private static func macAvailableMemoryMb() -> Int? {
    var stats = vm_statistics64()
    var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64_data_t>.stride / MemoryLayout<integer_t>.stride)
    let host = mach_host_self()
    defer { mach_port_deallocate(mach_task_self_, host) }
    let status = withUnsafeMutablePointer(to: &stats) { pointer in
      pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
        host_statistics64(host, HOST_VM_INFO64, $0, &count)
      }
    }
    var pageSize: vm_size_t = 0
    guard status == KERN_SUCCESS, host_page_size(host, &pageSize) == KERN_SUCCESS, pageSize > 0 else { return nil }
    let pages = UInt64(stats.free_count) + UInt64(stats.inactive_count)
    return Int(pages * UInt64(pageSize) / (1024 * 1024))
  }
  #endif

  // MARK: - Lab triggers (Profile builds only)

  #if os(iOS) && HUDA_LAB
  private static let isIPhoneJetsamLab = Bundle.main.bundleIdentifier == "com.aw.huda.phase8biphone"
  private static let jetsamBlockBytes = 16 * 1024 * 1024
  private static let jetsamMaxBlocks = 128 // 2,048 MiB
  @MainActor private var jetsamBlocks: [UnsafeMutableRawPointer] = []
  @MainActor private var jetsamTimer: Timer?
  @MainActor private var jetsamFromLaunch: Bool?
  @MainActor private var jetsamResult: FlutterResult?

  @MainActor private func runIPhoneJetsam(fromLaunch: Bool, result: @escaping FlutterResult) {
    guard !fromLaunch || Self.isIPhoneJetsamLab,
      UIApplication.shared.applicationState == .active
    else { result("Allocation unavailable"); return }
    guard jetsamTimer == nil else { result("Allocation already running"); return }
    jetsamFromLaunch = fromLaunch
    jetsamResult = result
    NotificationCenter.default.addObserver(
      self, selector: #selector(jetsamWillResignActive(_:)),
      name: UIApplication.willResignActiveNotification, object: nil)
    let timer = Timer(timeInterval: 0.1, target: self, selector: #selector(allocateJetsamBlock(_:)),
                      userInfo: nil, repeats: true)
    jetsamTimer = timer
    RunLoop.main.add(timer, forMode: .common)
    NSLog("HUDA_LAB iPhone jetsam native allocation started")
  }

  @MainActor @objc private func jetsamWillResignActive(_ notification: Notification) {
    stopIPhoneJetsam("Allocation stopped in background")
  }

  @MainActor @objc private func allocateJetsamBlock(_ timer: Timer) {
    guard timer === jetsamTimer else { return }
    guard UIApplication.shared.applicationState == .active else {
      stopIPhoneJetsam("Allocation stopped in background")
      return
    }
    guard let block = mmap(nil, Self.jetsamBlockBytes, PROT_READ | PROT_WRITE,
                           MAP_PRIVATE | MAP_ANON, -1, 0), block != MAP_FAILED else {
      stopIPhoneJetsam("Native memory allocation failed")
      return
    }
    // Fill every page so it is resident and cannot cheaply compress to zeros.
    arc4random_buf(block, Self.jetsamBlockBytes)
    jetsamBlocks.append(block)
    if jetsamBlocks.count == Self.jetsamMaxBlocks {
      NSLog("HUDA_LAB iPhone jetsam reached 2048 MiB cap")
      stopIPhoneJetsam("Allocation reached the 2048 MiB cap")
    }
  }

  @MainActor private func stopIPhoneJetsam(_ reason: String) {
    jetsamTimer?.invalidate()
    jetsamTimer = nil
    NotificationCenter.default.removeObserver(self, name: UIApplication.willResignActiveNotification, object: nil)
    for block in jetsamBlocks { munmap(block, Self.jetsamBlockBytes) }
    jetsamBlocks.removeAll()
    jetsamFromLaunch = nil
    let result = jetsamResult
    jetsamResult = nil
    result?(reason)
  }
  #endif

  #if HUDA_LAB
  /// `-hudaLab <mode>` (and optionally `-hudaLabDelay <seconds>`, default 8)
  /// on the launch command line, e.g.
  /// `xcrun simctl launch <device> com.aw.huda -hudaLab nsexception`.
  private static func scheduleLabTriggerFromArguments() {
    let arguments = ProcessInfo.processInfo.arguments
    guard let index = arguments.firstIndex(of: "-hudaLab"), index + 1 < arguments.count else { return }
    let mode = arguments[index + 1]
    var delay = 8.0
    if let at = arguments.firstIndex(of: "-hudaLabDelay"), at + 1 < arguments.count,
      let value = Double(arguments[at + 1])
    {
      delay = value
    }
    DispatchQueue.main.asyncAfter(deadline: .now() + delay) { _ = labTrigger(mode) }
  }

  /// Crash-reporting lab triggers (plan Phase 8). Main thread.
  static func labTrigger(_ mode: String) -> Bool {
    NSLog("HUDA_LAB trigger: %@", mode)
    switch mode {
    case "nsexception":
      NSException(
        name: NSExceptionName("HudaLabException"),
        reason: "labcrash: NSException from the diagnostics lab",
        userInfo: ["lab_mode": mode]
      ).raise()
    case "fatal":
      fatalError("labcrash: fatalError from the diagnostics lab")
    case "badptr":
      UnsafeMutablePointer<Int>(bitPattern: 8)?.pointee = 1
    case "hang":
      Thread.sleep(forTimeInterval: 3.5)
    case "handled":
      shared.recordHandled(
        "lab_handled",
        NSError(domain: "HudaLabDomain", code: 7, userInfo: [NSLocalizedDescriptionKey: "labcrash: handled failure"]))
    default:
      return false
    }
    return true
  }
  #endif
}

/// A value moved between queues by a single owner at a time (Swift 6 can't
/// see that `[String: Any]` from the channel is only plain values).
private struct Unchecked<Value>: @unchecked Sendable {
  let value: Value
  init(_ value: Value) { self.value = value }
}

/// The MetricKit subscriber. Payloads are written synchronously inside the
/// callback (any thread), because MetricKit delivers each one once.
@available(iOS 14.0, macOS 12.0, *)
private final class HudaMetricSubscriber: NSObject, MXMetricManagerSubscriber {
  func didReceive(_ payloads: [MXDiagnosticPayload]) {
    HudaDiagnostics.shared.persistDiagnostics(payloads)
  }

  func didReceive(_ payloads: [MXMetricPayload]) {
    HudaDiagnostics.shared.persistMetrics(payloads)
  }
}

#if os(macOS)
/// macOS principal class (`NSPrincipalClass` in `macos/Runner/Info.plist`).
/// AppKit reports both recoverable event-loop exceptions and some uncaught
/// exceptions during termination. Let AppKit report first: it can terminate
/// here, or call the chained uncaught handler before returning.
@objc(HudaApplication)
final class HudaApplication: NSApplication {
  override func reportException(_ exception: NSException) {
    super.reportException(exception)
    if !UserDefaults.standard.bool(forKey: "NSApplicationCrashOnExceptions") {
      HudaDiagnostics.shared.recordCaughtException(exception)
    }
  }
}
#endif
