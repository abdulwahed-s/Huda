// Video sharing encoder for iOS and macOS: `com.aw.huda/video`
// (`VideoEncoder` in Dart, lib/core/services/video/video_encoder.dart).
//
// The same file lives in `ios/Runner/` and `macos/Runner/`. Keep the two
// byte-identical (platform code goes in `#if os(iOS)` / `#if os(macOS)`).
//
// Channel:
// - `isSupported` → Bool.
// - `open {outputPath, width, height, fps, duration, clips: [{path, at}],
//   resumable}` → `{id, frames, resumable}`; `frames` is the session's
//   binary channel.
// - `finish {id}` → the output path once the MP4 is complete.
// - `resume {id}` → the frames kept, after a resumable session lost its
//   writer: the next frame sent must be that one.
// - `cancel {id}` → nil; the partial file is deleted.
//
// Two writers:
// - `HudaVideoSession` writes the MP4 in one go (macOS).
// - `HudaSegmentedVideoSession` (`resumable`, iOS) keeps the finished work
//   when iOS takes the hardware encoder away with the app in the
//   background: the picture goes into short-lived segment files, and
//   `finish` joins them without encoding the picture again.
//
// Frames arrive on the session channel as raw RGBA, one frame per message.
// The handler swizzles them straight into a pooled BGRA CVPixelBuffer (the
// one copy a frame needs; macOS message bytes are only valid during the
// handler), then the session queue appends it and replies `[0]`, or `[1]` +
// UTF-8 `code\nmessage` on failure. AVAssetWriter does H.264 (High, BT.709
// tagged) and AAC-LC; the sound track is the clips at their offsets over
// silence, 44.1 kHz stereo, always present.

#if os(iOS)
@preconcurrency import Flutter
#else
@preconcurrency import FlutterMacOS
#endif
import AVFoundation
import Accelerate
import CoreMedia
import CoreVideo
import Foundation

#if os(iOS)
  import UIKit
#endif

enum HudaVideoChannel {
  static func register(messenger: FlutterBinaryMessenger) -> FlutterMethodChannel {
    let registry = HudaVideoRegistry(messenger: messenger)
    let channel = FlutterMethodChannel(name: "com.aw.huda/video", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      registry.handle(call, result)
    }
    return channel
  }
}

/// Codes match `VideoEncoderError` in Dart.
struct HudaVideoError: Error {
  let code: String
  let message: String

  static func invalid(_ what: String) -> HudaVideoError {
    HudaVideoError(code: "invalid_argument", message: "Bad or missing \(what).")
  }

  var flutter: FlutterError { FlutterError(code: code, message: message, details: nil) }

  var reply: Data {
    var data = Data([1])
    data.append(Data("\(code)\n\(message)".utf8))
    return data
  }
}

private final class HudaVideoRegistry: @unchecked Sendable {
  private let messenger: FlutterBinaryMessenger
  private let lock = NSLock()
  private var sessions: [Int: (session: HudaVideoWriting, channel: FlutterBasicMessageChannel)] = [:]
  private var nextId = 1
  private let control = DispatchQueue(
    label: "com.aw.huda.video.control", qos: .userInitiated, attributes: .concurrent)
  /// iOS runs frame handlers off the main thread. The macOS embedder has no
  /// background task queues (its engine doesn't implement
  /// `makeBackgroundTaskQueue` and throws if asked), so there they run on the
  /// main thread.
  #if os(iOS)
    private lazy var frameQueue: (NSObjectProtocol & FlutterTaskQueue)? =
      messenger.makeBackgroundTaskQueue?()
  #else
    private let frameQueue: (NSObjectProtocol & FlutterTaskQueue)? = nil
  #endif

  init(messenger: FlutterBinaryMessenger) {
    self.messenger = messenger
  }

  func handle(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    switch call.method {
    case "isSupported":
      result(HudaVideoSession.isSupported)
    case "open":
      open(call.arguments as? [String: Any] ?? [:], result)
    case "finish":
      finish(call.arguments as? [String: Any] ?? [:], result)
    case "resume":
      resume(call.arguments as? [String: Any] ?? [:], result)
    case "cancel":
      cancel(call.arguments as? [String: Any] ?? [:], result)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func open(_ arguments: [String: Any], _ result: @escaping FlutterResult) {
    let config: HudaVideoSession.Config
    do {
      config = try HudaVideoSession.Config(arguments)
    } catch let error as HudaVideoError {
      result(error.flutter)
      return
    } catch {
      result(FlutterError(code: "codec", message: "\(error)", details: nil))
      return
    }
    control.async {
      let session: HudaVideoWriting
      do {
        session = config.resumable
          ? try HudaSegmentedVideoSession(config: config)
          : try HudaVideoSession(config: config)
      } catch let error as HudaVideoError {
        DispatchQueue.main.async { result(error.flutter) }
        return
      } catch {
        DispatchQueue.main.async {
          result(FlutterError(code: "codec", message: "\(error)", details: nil))
        }
        return
      }
      // Channel handlers are registered on the main thread (the macOS
      // embedder's handler table isn't locked).
      DispatchQueue.main.async {
        self.lock.lock()
        let id = self.nextId
        self.nextId += 1
        self.lock.unlock()
        let name = "com.aw.huda/video/frames/\(id)"
        let channel = FlutterBasicMessageChannel(
          name: name,
          binaryMessenger: self.messenger,
          codec: FlutterBinaryCodec.sharedInstance(),
          taskQueue: self.frameQueue)
        channel.setMessageHandler { message, reply in
          guard let data = message as? Data else {
            reply(HudaVideoError.invalid("frame").reply)
            return
          }
          session.accept(frame: data) { outcome in
            reply(outcome?.reply ?? Data([0]))
          }
        }
        self.lock.lock()
        self.sessions[id] = (session, channel)
        self.lock.unlock()
        result(["id": id, "frames": name, "resumable": config.resumable])
      }
    }
  }

  private func take(_ arguments: [String: Any]) -> (
    session: HudaVideoWriting, channel: FlutterBasicMessageChannel
  )? {
    guard let id = arguments["id"] as? Int else { return nil }
    lock.lock()
    defer { lock.unlock() }
    return sessions.removeValue(forKey: id)
  }

  // Main thread only. Keep cancellation reachable until finish replies.
  private var finishing: [Int: HudaVideoWriting] = [:]

  private func resumableSession(_ arguments: [String: Any]) -> HudaSegmentedVideoSession? {
    guard let id = arguments["id"] as? Int else { return nil }
    lock.lock()
    defer { lock.unlock() }
    return sessions[id]?.session as? HudaSegmentedVideoSession
  }

  private func resume(_ arguments: [String: Any], _ result: @escaping FlutterResult) {
    guard let session = resumableSession(arguments) else {
      result(FlutterError(code: "closed", message: "No video session to resume.", details: nil))
      return
    }
    session.resume { outcome in
      DispatchQueue.main.async {
        switch outcome {
        case .success(let frames): result(frames)
        case .failure(let error): result(error.flutter)
        }
      }
    }
  }

  private func finish(_ arguments: [String: Any], _ result: @escaping FlutterResult) {
    // A resumable session stays open until its file is complete: joining
    // can lose its writer to the background as well.
    if let session = resumableSession(arguments) {
      session.finish { outcome in
        DispatchQueue.main.async {
          switch outcome {
          case .success(let path):
            self.take(arguments)?.channel.setMessageHandler(nil)
            result(path)
          case .failure(let error): result(error.flutter)
          }
        }
      }
      return
    }
    guard let id = arguments["id"] as? Int, let entry = take(arguments) else {
      result(FlutterError(code: "closed", message: "No video session.", details: nil))
      return
    }
    entry.channel.setMessageHandler(nil)
    finishing[id] = entry.session
    entry.session.finish { outcome in
      DispatchQueue.main.async {
        self.finishing[id] = nil
        switch outcome {
        case .success(let path): result(path)
        case .failure(let error): result(error.flutter)
        }
      }
    }
  }

  private func cancel(_ arguments: [String: Any], _ result: @escaping FlutterResult) {
    if let id = arguments["id"] as? Int, let session = finishing[id] {
      session.cancel { DispatchQueue.main.async { result(nil) } }
      return
    }
    guard let entry = take(arguments) else {
      result(nil)
      return
    }
    entry.channel.setMessageHandler(nil)
    entry.session.cancel {
      DispatchQueue.main.async { result(nil) }
    }
  }
}

/// One open MP4 being made.
private protocol HudaVideoWriting: AnyObject, Sendable {
  /// Handler thread: takes one RGBA frame, then calls [done] with nil
  /// (taken) or an error.
  func accept(frame: Data, done: @escaping (HudaVideoError?) -> Void)
  func finish(_ done: @escaping (Result<String, HudaVideoError>) -> Void)
  func cancel(_ done: @escaping () -> Void)
}

private final class HudaVideoSession: HudaVideoWriting, @unchecked Sendable {
  struct Config {
    let output: URL
    let width: Int
    let height: Int
    let fps: Int32
    let duration: Double
    let clips: [(url: URL, at: Double)]
    let resumable: Bool

    var frameLimit: Int { Int((duration * Double(fps) - 1e-6).rounded(.up)) }

    init(_ arguments: [String: Any]) throws {
      guard let path = arguments["outputPath"] as? String, !path.isEmpty else {
        throw HudaVideoError.invalid("outputPath")
      }
      guard let width = arguments["width"] as? Int else { throw HudaVideoError.invalid("width") }
      guard let height = arguments["height"] as? Int else { throw HudaVideoError.invalid("height") }
      guard let fps = arguments["fps"] as? Int else { throw HudaVideoError.invalid("fps") }
      guard let duration = (arguments["duration"] as? NSNumber)?.doubleValue else {
        throw HudaVideoError.invalid("duration")
      }
      guard width > 0, height > 0, width % 2 == 0, height % 2 == 0 else {
        throw HudaVideoError(
          code: "invalid_argument", message: "Size must be positive and even: \(width)x\(height).")
      }
      guard fps > 0, fps <= 120 else { throw HudaVideoError.invalid("fps") }
      guard duration > 0, duration.isFinite else { throw HudaVideoError.invalid("duration") }
      var clips: [(url: URL, at: Double)] = []
      for item in arguments["clips"] as? [Any] ?? [] {
        guard
          let clip = item as? [String: Any],
          let clipPath = clip["path"] as? String, !clipPath.isEmpty,
          let at = (clip["at"] as? NSNumber)?.doubleValue, at >= 0, at.isFinite
        else { throw HudaVideoError.invalid("clip") }
        clips.append((url: URL(fileURLWithPath: clipPath), at: at))
      }
      self.output = URL(fileURLWithPath: path)
      self.width = width
      self.height = height
      self.fps = Int32(fps)
      self.duration = duration
      self.clips = clips
      self.resumable = arguments["resumable"] as? Bool ?? false
    }
  }

  /// AVAssetWriter's H.264 and AAC encoders ship with every supported OS
  /// version (hardware where present, software otherwise).
  static let isSupported = true

  /// About 0.16 bits per pixel per frame: 1080×1920@30 ≈ 10 Mb/s,
  /// 720×1280@30 ≈ 4.4 Mb/s.
  static func bitrate(width: Int, height: Int, fps: Int32) -> Int {
    min(max(width * height * Int(fps) * 16 / 100, 1_000_000), 40_000_000)
  }

  static func videoSettings(_ config: Config) -> [String: Any] {
    let bt709: [String: Any] = [
      AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2,
      AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_709_2,
      AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2,
    ]
    return [
      AVVideoCodecKey: AVVideoCodecType.h264,
      AVVideoWidthKey: config.width,
      AVVideoHeightKey: config.height,
      AVVideoColorPropertiesKey: bt709,
      AVVideoCompressionPropertiesKey: [
        AVVideoAverageBitRateKey: bitrate(
          width: config.width, height: config.height, fps: config.fps),
        AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel,
        AVVideoH264EntropyModeKey: AVVideoH264EntropyModeCABAC,
        AVVideoMaxKeyFrameIntervalKey: Int(config.fps) * 2,
        AVVideoExpectedSourceFrameRateKey: Int(config.fps),
      ] as [String: Any],
    ]
  }

  static func bufferAttributes(_ config: Config) -> [String: Any] {
    [
      kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
      kCVPixelBufferWidthKey as String: config.width,
      kCVPixelBufferHeightKey as String: config.height,
      kCVPixelBufferIOSurfacePropertiesKey as String: [String: Any](),
    ]
  }

  private let config: Config
  private let writer: AVAssetWriter
  private let videoInput: AVAssetWriterInput
  private let audioInput: AVAssetWriterInput
  private let adaptor: AVAssetWriterInputPixelBufferAdaptor
  private let audio: HudaAudioTimeline
  private let queue = DispatchQueue(label: "com.aw.huda.video.session", qos: .userInitiated)
  private let lock = NSLock()
  // Guarded by `lock`.
  private var cancelled = false
  private var closed = false
  private var failure: HudaVideoError?
  // Handler thread only (frames arrive in order on one channel).
  private var nextFrame = 0
  // Session queue only.
  private var pendingAudio: CMSampleBuffer?
  private var audioFinished = false

  init(config: Config) throws {
    self.config = config
    for clip in config.clips {
      try HudaAudioTimeline.probe(clip.url)
    }
    let fileManager = FileManager.default
    try? fileManager.createDirectory(
      at: config.output.deletingLastPathComponent(), withIntermediateDirectories: true)
    if fileManager.fileExists(atPath: config.output.path) {
      try? fileManager.removeItem(at: config.output)
    }
    do {
      writer = try AVAssetWriter(outputURL: config.output, fileType: .mp4)
    } catch {
      throw HudaVideoError(code: "io", message: "Can't create \(config.output.path): \(error)")
    }
    writer.shouldOptimizeForNetworkUse = true

    let videoSettings = Self.videoSettings(config)
    guard writer.canApply(outputSettings: videoSettings, forMediaType: .video) else {
      throw HudaVideoError(
        code: "unsupported", message: "No H.264 encoder for \(config.width)x\(config.height).")
    }
    videoInput = AVAssetWriterInput(mediaType: .video, outputSettings: videoSettings)
    videoInput.expectsMediaDataInRealTime = false
    adaptor = AVAssetWriterInputPixelBufferAdaptor(
      assetWriterInput: videoInput,
      sourcePixelBufferAttributes: Self.bufferAttributes(config))

    audioInput = AVAssetWriterInput(mediaType: .audio, outputSettings: HudaAudioTimeline.aacSettings)
    audioInput.expectsMediaDataInRealTime = false
    guard writer.canAdd(videoInput), writer.canAdd(audioInput) else {
      throw HudaVideoError(code: "encoder_unavailable", message: "AVAssetWriter refused the tracks.")
    }
    writer.add(videoInput)
    writer.add(audioInput)

    audio = try HudaAudioTimeline(clips: config.clips, duration: config.duration)

    guard writer.startWriting() else {
      let error = writer.error
      try? fileManager.removeItem(at: config.output)
      throw HudaVideoError(
        code: Self.code(for: error, fallback: "encoder_unavailable"),
        message: "Can't start writing: \(error.map { "\($0)" } ?? "unknown")")
    }
    writer.startSession(atSourceTime: .zero)
  }

  static func code(for error: Error?, fallback: String) -> String {
    guard let error = error as NSError? else { return fallback }
    if error.domain == AVFoundationErrorDomain, error.code == AVError.Code.diskFull.rawValue {
      return "io"
    }
    if error.domain == NSCocoaErrorDomain || error.domain == NSPOSIXErrorDomain { return "io" }
    return fallback
  }

  private func state() -> (cancelled: Bool, failure: HudaVideoError?, closed: Bool) {
    lock.lock()
    defer { lock.unlock() }
    return (cancelled, failure, closed)
  }

  /// Handler thread: copies the frame into a pixel buffer now, appends on
  /// the session queue, then calls [done] with nil (taken) or an error.
  func accept(frame: Data, done: @escaping (HudaVideoError?) -> Void) {
    let current = state()
    if let failure = current.failure { return done(failure) }
    if current.closed || current.cancelled {
      return done(HudaVideoError(code: "closed", message: "The session is closed."))
    }
    let bytes = config.width * config.height * 4
    guard frame.count == bytes else {
      return done(
        HudaVideoError(
          code: "invalid_argument", message: "A frame must be \(bytes) bytes, got \(frame.count)."))
    }
    if nextFrame >= config.frameLimit { return done(nil) }
    let index = nextFrame
    let buffer: CVPixelBuffer
    do {
      buffer = try pixelBuffer(from: frame)
    } catch let error as HudaVideoError {
      fail(error)
      return done(error)
    } catch {
      let wrapped = HudaVideoError(code: "codec", message: "\(error)")
      fail(wrapped)
      return done(wrapped)
    }
    nextFrame += 1
    queue.async {
      done(self.append(buffer, index: index))
    }
  }

  private func pixelBuffer(from frame: Data) throws -> CVPixelBuffer {
    guard let pool = adaptor.pixelBufferPool else {
      throw HudaVideoError(
        code: "codec", message: "No pixel buffer pool (writer status \(writer.status.rawValue)).")
    }
    return try Self.pixelBuffer(from: frame, pool: pool, config: config)
  }

  static func pixelBuffer(
    from frame: Data, pool: CVPixelBufferPool, config: Config
  ) throws -> CVPixelBuffer {
    var made: CVPixelBuffer?
    let status = CVPixelBufferPoolCreatePixelBuffer(kCFAllocatorDefault, pool, &made)
    guard status == kCVReturnSuccess, let buffer = made else {
      throw HudaVideoError(code: "codec", message: "Pixel buffer allocation failed (\(status)).")
    }
    guard CVPixelBufferLockBaseAddress(buffer, []) == kCVReturnSuccess else {
      throw HudaVideoError(code: "codec", message: "Cannot lock the pixel buffer.")
    }
    defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
    guard let base = CVPixelBufferGetBaseAddress(buffer) else {
      throw HudaVideoError(code: "codec", message: "Pixel buffer has no memory.")
    }
    let width = vImagePixelCount(config.width)
    let height = vImagePixelCount(config.height)
    let error: vImage_Error = frame.withUnsafeBytes { raw in
      var source = vImage_Buffer(
        data: UnsafeMutableRawPointer(mutating: raw.baseAddress!),
        height: height, width: width, rowBytes: config.width * 4)
      var destination = vImage_Buffer(
        data: base, height: height, width: width,
        rowBytes: CVPixelBufferGetBytesPerRow(buffer))
      // RGBA → BGRA.
      let map: [UInt8] = [2, 1, 0, 3]
      return vImagePermuteChannels_ARGB8888(&source, &destination, map, vImage_Flags(kvImageNoFlags))
    }
    guard error == kvImageNoError else {
      throw HudaVideoError(code: "codec", message: "Pixel conversion failed (\(error)).")
    }
    // Tag the RGB the same as the output so VideoToolbox converts with the
    // BT.709 matrix and doesn't touch the transfer curve.
    CVBufferSetAttachment(
      buffer, kCVImageBufferColorPrimariesKey, kCVImageBufferColorPrimaries_ITU_R_709_2,
      .shouldPropagate)
    CVBufferSetAttachment(
      buffer, kCVImageBufferTransferFunctionKey, kCVImageBufferTransferFunction_ITU_R_709_2,
      .shouldPropagate)
    CVBufferSetAttachment(
      buffer, kCVImageBufferYCbCrMatrixKey, kCVImageBufferYCbCrMatrix_ITU_R_709_2,
      .shouldPropagate)
    return buffer
  }

  /// Session queue. Keeps the audio about a second ahead so the writer's
  /// interleaving never waits on it.
  private func append(_ buffer: CVPixelBuffer, index: Int) -> HudaVideoError? {
    let current = state()
    if let failure = current.failure { return failure }
    if current.cancelled { return HudaVideoError(code: "closed", message: "Cancelled.") }
    let time = CMTime(value: CMTimeValue(index), timescale: config.fps)
    do {
      try pumpAudio(until: time.seconds + 1.0)
      let deadline = Date().addingTimeInterval(20)
      while !videoInput.isReadyForMoreMediaData {
        if state().cancelled { return HudaVideoError(code: "closed", message: "Cancelled.") }
        try checkWriter()
        if try !pumpAudioOnce() { usleep(1_000) }
        if Date() > deadline {
          throw HudaVideoError(code: "codec", message: "The video writer stopped taking frames.")
        }
      }
      guard adaptor.append(buffer, withPresentationTime: time) else {
        try checkWriter()
        throw HudaVideoError(code: "codec", message: "Frame \(index) was refused.")
      }
      return nil
    } catch let error as HudaVideoError {
      failNow(error)
      return error
    } catch {
      let wrapped = HudaVideoError(code: "codec", message: "\(error)")
      failNow(wrapped)
      return wrapped
    }
  }

  private func checkWriter() throws {
    if writer.status == .failed {
      throw HudaVideoError(
        code: Self.code(for: writer.error, fallback: "codec"),
        message: "Writer failed: \(writer.error.map { "\($0)" } ?? "unknown")")
    }
  }

  /// Appends one audio chunk if the input takes it; false when nothing was
  /// appended (not ready, or the timeline is done).
  private func pumpAudioOnce() throws -> Bool {
    if audioFinished { return false }
    guard audioInput.isReadyForMoreMediaData else { return false }
    if pendingAudio == nil { pendingAudio = try audio.next() }
    guard let sample = pendingAudio else {
      // The timeline is done (it runs ahead of the video). Mark the input
      // finished now: an open audio input with no more samples makes the
      // writer hold back the last second of video for interleaving, and
      // `videoInput` never becomes ready again (found in phase 3).
      if audio.isDone {
        audioInput.markAsFinished()
        audioFinished = true
      }
      return false
    }
    guard audioInput.append(sample) else {
      try checkWriter()
      throw HudaVideoError(code: "codec", message: "Audio was refused.")
    }
    pendingAudio = nil
    return true
  }

  private func pumpAudio(until seconds: Double) throws {
    while audio.seconds < seconds, !audio.isDone || pendingAudio != nil {
      if try !pumpAudioOnce() { return }
    }
  }

  func finish(_ done: @escaping (Result<String, HudaVideoError>) -> Void) {
    queue.async {
      let current = self.state()
      if let failure = current.failure { return done(.failure(failure)) }
      if current.cancelled || current.closed {
        return done(.failure(HudaVideoError(code: "closed", message: "The session is closed.")))
      }
      do {
        guard self.nextFrame > 0 else {
          throw HudaVideoError(code: "invalid_argument", message: "No frames were added.")
        }
        self.videoInput.markAsFinished()
        let deadline = Date().addingTimeInterval(60)
        while !self.audio.isDone || self.pendingAudio != nil {
          if self.state().cancelled { throw HudaVideoError(code: "closed", message: "Cancelled.") }
          try self.checkWriter()
          if try !self.pumpAudioOnce() { usleep(1_000) }
          if Date() > deadline {
            throw HudaVideoError(code: "codec", message: "The audio writer stopped taking samples.")
          }
        }
        if !self.audioFinished {
          self.audioInput.markAsFinished()
          self.audioFinished = true
        }
        self.writer.endSession(
          atSourceTime: CMTime(seconds: self.config.duration, preferredTimescale: 90_000))
        let finished = DispatchSemaphore(value: 0)
        self.writer.finishWriting { finished.signal() }
        finished.wait()
        guard self.writer.status == .completed else {
          try self.checkWriter()
          throw HudaVideoError(
            code: "codec", message: "Writer ended as \(self.writer.status.rawValue).")
        }
        self.lock.lock()
        if self.cancelled {
          self.lock.unlock()
          throw HudaVideoError(code: "closed", message: "Cancelled.")
        }
        self.closed = true
        self.lock.unlock()
        self.audio.release()
        done(.success(self.config.output.path))
      } catch let error as HudaVideoError {
        self.failNow(error)
        done(.failure(error))
      } catch {
        let wrapped = HudaVideoError(code: "codec", message: "\(error)")
        self.failNow(wrapped)
        done(.failure(wrapped))
      }
    }
  }

  func cancel(_ done: @escaping () -> Void) {
    lock.lock()
    cancelled = true
    lock.unlock()
    queue.async {
      self.failNow(HudaVideoError(code: "closed", message: "Cancelled."))
      done()
    }
  }

  /// Any thread: records the failure; the session queue cleans up.
  private func fail(_ error: HudaVideoError) {
    queue.async { self.failNow(error) }
  }

  /// Session queue: stops the writer and deletes the partial file, once.
  private func failNow(_ error: HudaVideoError) {
    lock.lock()
    if closed {
      lock.unlock()
      return
    }
    closed = true
    if failure == nil { failure = error }
    lock.unlock()
    if writer.status == .writing { writer.cancelWriting() }
    audio.release()
    pendingAudio = nil
    try? FileManager.default.removeItem(at: config.output)
  }
}

/// The resumable writer (iOS). iOS takes the hardware encoder away when
/// Huda goes to the background, and AVAssetWriter then fails for good
/// (AVError -11847), so the picture is written as segments:
///
/// - Leaving the front closes the open segment at a frame boundary; the
///   next frame opens another.
/// - Segments are fragmented QuickTime files, so when iOS ends the writer
///   before it could close, the frames up to the last fragment are still
///   there. `resume` counts them and Dart goes on from the next frame.
/// - `finish` joins the segments into the MP4. The compressed picture is
///   copied as it is, with each frame's time counted from the film's start,
///   and the sound is written once, as one track, so a join never moves it.
private final class HudaSegmentedVideoSession: HudaVideoWriting, @unchecked Sendable {
  typealias Config = HudaVideoSession.Config

  /// A closed segment: its first [frames] pictures count.
  private struct Segment {
    let url: URL
    let frames: Int
  }

  /// The segment being written.
  private struct Open {
    let url: URL
    let writer: AVAssetWriter
    let input: AVAssetWriterInput
    let adaptor: AVAssetWriterInputPixelBufferAdaptor
    let start: Int
    var frames = 0
  }

  private let config: Config
  private let folder: URL
  private let pool: CVPixelBufferPool
  private let queue = DispatchQueue(label: "com.aw.huda.video.session", qos: .userInitiated)
  private let lock = NSLock()
  // Guarded by `lock`.
  private var cancelled = false
  private var closed = false
  private var failure: HudaVideoError?
  private var nextFrame = 0
  // Session queue only.
  private var segments: [Segment] = []
  private var open: Open?
  private var made = 0
  #if os(iOS)
    private var observers: [NSObjectProtocol] = []
  #endif

  private var kept: Int { segments.reduce(0) { $0 + $1.frames } }

  init(config: Config) throws {
    self.config = config
    folder = config.output.deletingPathExtension().appendingPathExtension("segments")
    for clip in config.clips { try HudaAudioTimeline.probe(clip.url) }
    var made: CVPixelBufferPool?
    CVPixelBufferPoolCreate(
      kCFAllocatorDefault, nil, HudaVideoSession.bufferAttributes(config) as CFDictionary, &made)
    guard let made else {
      throw HudaVideoError(code: "encoder_unavailable", message: "No pixel buffer pool.")
    }
    pool = made
    let files = FileManager.default
    try? files.removeItem(at: folder)
    try? files.removeItem(at: config.output)
    do {
      try files.createDirectory(at: folder, withIntermediateDirectories: true)
    } catch {
      throw HudaVideoError(code: "io", message: "Can't create \(folder.path): \(error)")
    }
    // Open the first one now, so a missing encoder is reported by `open`.
    do {
      open = try openSegment(at: 0)
    } catch {
      try? files.removeItem(at: folder)
      throw error
    }
    #if os(iOS)
      // Resigning is the last moment the encoder surely works; entering the
      // background catches what was painted in between.
      for name in [
        UIApplication.willResignActiveNotification, UIApplication.didEnterBackgroundNotification,
      ] {
        observers.append(
          NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) {
            [weak self] _ in self?.leaveFront()
          })
      }
    #endif
  }

  #if os(iOS)
    deinit { observers.forEach(NotificationCenter.default.removeObserver) }

    private func leaveFront() {
      var task = UIBackgroundTaskIdentifier.invalid
      let end = {
        guard task != .invalid else { return }
        UIApplication.shared.endBackgroundTask(task)
        task = .invalid
      }
      task = UIApplication.shared.beginBackgroundTask(withName: "Huda video segment", expirationHandler: end)
      checkpoint { DispatchQueue.main.async(execute: end) }
    }
  #endif

  private func state() -> (cancelled: Bool, failure: HudaVideoError?, closed: Bool) {
    lock.lock()
    defer { lock.unlock() }
    return (cancelled, failure, closed)
  }

  private func setFailure(_ error: HudaVideoError) {
    lock.lock()
    if failure == nil { failure = error }
    lock.unlock()
  }

  // ------------------------------------------------------------- frames

  func accept(frame: Data, done: @escaping (HudaVideoError?) -> Void) {
    let current = state()
    if let failure = current.failure { return done(failure) }
    if current.closed || current.cancelled {
      return done(HudaVideoError(code: "closed", message: "The session is closed."))
    }
    let bytes = config.width * config.height * 4
    guard frame.count == bytes else {
      return done(
        HudaVideoError(
          code: "invalid_argument", message: "A frame must be \(bytes) bytes, got \(frame.count)."))
    }
    lock.lock()
    let index = nextFrame
    if index < config.frameLimit { nextFrame += 1 }
    lock.unlock()
    if index >= config.frameLimit { return done(nil) }
    let buffer: CVPixelBuffer
    do {
      buffer = try HudaVideoSession.pixelBuffer(from: frame, pool: pool, config: config)
    } catch {
      let wrapped = error as? HudaVideoError ?? HudaVideoError(code: "codec", message: "\(error)")
      setFailure(wrapped)
      return done(wrapped)
    }
    queue.async { done(self.append(buffer, index: index)) }
  }

  private func append(_ buffer: CVPixelBuffer, index: Int) -> HudaVideoError? {
    let current = state()
    if let failure = current.failure { return failure }
    if current.cancelled { return HudaVideoError(code: "closed", message: "Cancelled.") }
    do {
      if open == nil { open = try openSegment(at: index) }
      guard let segment = open else { return nil }
      let deadline = Date().addingTimeInterval(20)
      while !segment.input.isReadyForMoreMediaData {
        if state().cancelled { return HudaVideoError(code: "closed", message: "Cancelled.") }
        try Self.check(segment.writer)
        usleep(1_000)
        if Date() > deadline {
          throw HudaVideoError(code: "codec", message: "The video writer stopped taking frames.")
        }
      }
      let time = CMTime(value: CMTimeValue(index - segment.start), timescale: config.fps)
      guard segment.adaptor.append(buffer, withPresentationTime: time) else {
        try Self.check(segment.writer)
        throw HudaVideoError(code: "codec", message: "Frame \(index) was refused.")
      }
      open?.frames += 1
      return nil
    } catch {
      let wrapped = error as? HudaVideoError ?? HudaVideoError(code: "codec", message: "\(error)")
      setFailure(wrapped)
      return wrapped
    }
  }

  private static func check(_ writer: AVAssetWriter) throws {
    guard writer.status == .failed || writer.status == .cancelled else { return }
    throw failed(writer.error, "Writer failed")
  }

  /// `interrupted` when iOS took the encoder away; the frames so far stay.
  private static func failed(_ error: Error?, _ what: String) -> HudaVideoError {
    let lost = error as NSError?
    // `operationInterrupted` and `mediaServicesWereReset`, which only the
    // iOS SDK names.
    let interrupted =
      lost?.domain == AVFoundationErrorDomain && [-11847, -11819].contains(lost?.code)
    return HudaVideoError(
      code: interrupted ? "interrupted" : HudaVideoSession.code(for: error, fallback: "codec"),
      message: "\(what): \(error.map { "\($0)" } ?? "unknown")")
  }

  // ----------------------------------------------------------- segments

  private func openSegment(at frame: Int) throws -> Open {
    made += 1
    let url = folder.appendingPathComponent(String(format: "%04d.mov", made))
    let writer: AVAssetWriter
    do {
      writer = try AVAssetWriter(outputURL: url, fileType: .mov)
    } catch {
      throw HudaVideoError(code: "io", message: "Can't create \(url.path): \(error)")
    }
    // About this much is lost when the writer goes without closing.
    writer.movieFragmentInterval = CMTime(value: 1, timescale: 1)
    let settings = HudaVideoSession.videoSettings(config)
    guard writer.canApply(outputSettings: settings, forMediaType: .video) else {
      throw HudaVideoError(
        code: "unsupported", message: "No H.264 encoder for \(config.width)x\(config.height).")
    }
    let input = AVAssetWriterInput(mediaType: .video, outputSettings: settings)
    input.expectsMediaDataInRealTime = false
    let adaptor = AVAssetWriterInputPixelBufferAdaptor(
      assetWriterInput: input, sourcePixelBufferAttributes: nil)
    guard writer.canAdd(input) else {
      throw HudaVideoError(code: "encoder_unavailable", message: "AVAssetWriter refused the track.")
    }
    writer.add(input)
    guard writer.startWriting() else { throw Self.failed(writer.error, "Can't start writing") }
    writer.startSession(atSourceTime: .zero)
    return Open(url: url, writer: writer, input: input, adaptor: adaptor, start: frame)
  }

  /// Any thread: closes the open segment where it is.
  func checkpoint(_ done: @escaping () -> Void) {
    queue.async {
      let current = self.state()
      if !current.cancelled, !current.closed, current.failure == nil,
        let segment = self.open, segment.frames > 0
      {
        self.closeSegment()
      }
      done()
    }
  }

  /// Session queue: closes the open segment and keeps its frames; when the
  /// writer is already gone, what its fragments still hold. False when some
  /// frames were lost.
  @discardableResult
  private func closeSegment() -> Bool {
    guard let segment = open else { return true }
    open = nil
    guard segment.frames > 0 else {
      if segment.writer.status == .writing { segment.writer.cancelWriting() }
      try? FileManager.default.removeItem(at: segment.url)
      return true
    }
    if segment.writer.status == .writing {
      segment.input.markAsFinished()
      let finished = DispatchSemaphore(value: 0)
      segment.writer.finishWriting { finished.signal() }
      finished.wait()
      if segment.writer.status == .completed {
        segments.append(Segment(url: segment.url, frames: segment.frames))
        return true
      }
    }
    let frames = min(Self.readable(segment.url, fps: config.fps), segment.frames)
    if frames > 0 {
      segments.append(Segment(url: segment.url, frames: frames))
    } else {
      try? FileManager.default.removeItem(at: segment.url)
    }
    if frames < segment.frames {
      setFailure(Self.failed(segment.writer.error, "The segment was cut at \(frames)"))
      return false
    }
    return true
  }

  /// The frames of a cut segment that can be used: the longest run from the
  /// start, in decoding order, that is complete up to its last picture (so
  /// no kept picture refers to one that is missing).
  private static func readable(_ url: URL, fps: Int32) -> Int {
    let asset = AVURLAsset(url: url)
    guard let track = asset.tracks(withMediaType: .video).first,
      let reader = try? AVAssetReader(asset: asset)
    else { return 0 }
    let output = AVAssetReaderTrackOutput(track: track, outputSettings: nil)
    output.alwaysCopiesSampleData = false
    guard reader.canAdd(output) else { return 0 }
    reader.add(output)
    guard reader.startReading() else { return 0 }
    var times: [Int] = []
    while let sample = output.copyNextSampleBuffer() {
      guard CMSampleBufferGetNumSamples(sample) > 0,
        let frame = frameIndex(sample, fps: fps)
      else { continue }
      times.append(frame)
    }
    reader.cancelReading()
    return HudaVideoJoin.closedRun(times)
  }

  private static func frameIndex(_ sample: CMSampleBuffer, fps: Int32) -> Int? {
    let time = CMSampleBufferGetPresentationTimeStamp(sample)
    guard time.isValid else { return nil }
    return Int((time.seconds * Double(fps)).rounded())
  }

  /// After a failure: keeps what there is and says which frame comes next.
  func resume(_ done: @escaping (Result<Int, HudaVideoError>) -> Void) {
    queue.async {
      let current = self.state()
      if current.cancelled || current.closed {
        return done(.failure(HudaVideoError(code: "closed", message: "The session is closed.")))
      }
      self.closeSegment()
      let kept = self.kept
      self.lock.lock()
      self.failure = nil
      self.nextFrame = kept
      self.lock.unlock()
      done(.success(kept))
    }
  }

  // --------------------------------------------------------------- join

  func finish(_ done: @escaping (Result<String, HudaVideoError>) -> Void) {
    queue.async {
      let current = self.state()
      if let failure = current.failure { return done(.failure(failure)) }
      if current.cancelled || current.closed {
        return done(.failure(HudaVideoError(code: "closed", message: "The session is closed.")))
      }
      do {
        guard self.closeSegment() else {
          throw self.state().failure
            ?? HudaVideoError(code: "interrupted", message: "The last segment was cut.")
        }
        guard self.kept > 0 else {
          throw HudaVideoError(code: "invalid_argument", message: "No frames were added.")
        }
        try self.join()
        self.lock.lock()
        let cancelled = self.cancelled
        if !cancelled { self.closed = true }
        self.lock.unlock()
        if cancelled { throw HudaVideoError(code: "closed", message: "Cancelled.") }
        try? FileManager.default.removeItem(at: self.folder)
        done(.success(self.config.output.path))
      } catch {
        try? FileManager.default.removeItem(at: self.config.output)
        let wrapped =
          error as? HudaVideoError ?? HudaVideoError(code: "codec", message: "\(error)")
        self.setFailure(wrapped)
        done(.failure(wrapped))
      }
    }
  }

  private func join() throws {
    try? FileManager.default.removeItem(at: config.output)
    let writer: AVAssetWriter
    do {
      writer = try AVAssetWriter(outputURL: config.output, fileType: .mp4)
    } catch {
      throw HudaVideoError(code: "io", message: "Can't create \(config.output.path): \(error)")
    }
    var written = false
    defer { if !written, writer.status == .writing { writer.cancelWriting() } }
    writer.shouldOptimizeForNetworkUse = true

    var pictures = HudaSegmentReader(segments: segments.map { ($0.url, $0.frames) }, fps: config.fps)
    var next = try pictures.next()
    guard let format = next.flatMap(CMSampleBufferGetFormatDescription) else {
      throw HudaVideoError(code: "codec", message: "The segments hold no pictures.")
    }
    let video = AVAssetWriterInput(mediaType: .video, outputSettings: nil, sourceFormatHint: format)
    let audio = AVAssetWriterInput(mediaType: .audio, outputSettings: HudaAudioTimeline.aacSettings)
    video.expectsMediaDataInRealTime = false
    audio.expectsMediaDataInRealTime = false
    guard writer.canAdd(video), writer.canAdd(audio) else {
      throw HudaVideoError(code: "encoder_unavailable", message: "AVAssetWriter refused the tracks.")
    }
    writer.add(video)
    writer.add(audio)
    let timeline = try HudaAudioTimeline(clips: config.clips, duration: config.duration)
    defer { timeline.release() }
    guard writer.startWriting() else { throw Self.failed(writer.error, "Can't start joining") }
    writer.startSession(atSourceTime: .zero)

    var chunk = try timeline.next()
    var videoOpen = true, audioOpen = true
    var stalled = Date().addingTimeInterval(20)
    while videoOpen || audioOpen {
      if state().cancelled { throw HudaVideoError(code: "closed", message: "Cancelled.") }
      var moved = false
      if videoOpen, video.isReadyForMoreMediaData {
        if let sample = next {
          guard video.append(sample) else { throw Self.failed(writer.error, "A picture was refused") }
          next = try pictures.next()
        } else {
          video.markAsFinished()
          videoOpen = false
        }
        moved = true
      }
      if audioOpen, audio.isReadyForMoreMediaData {
        if let sample = chunk {
          guard audio.append(sample) else { throw Self.failed(writer.error, "Audio was refused") }
          chunk = try timeline.next()
        } else {
          audio.markAsFinished()
          audioOpen = false
        }
        moved = true
      }
      if moved {
        stalled = Date().addingTimeInterval(20)
      } else {
        try Self.check(writer)
        usleep(500)
        if Date() > stalled {
          throw HudaVideoError(code: "codec", message: "The writer stopped while joining.")
        }
      }
    }
    writer.endSession(
      atSourceTime: CMTime(seconds: config.duration, preferredTimescale: 90_000))
    let finished = DispatchSemaphore(value: 0)
    writer.finishWriting { finished.signal() }
    finished.wait()
    guard writer.status == .completed else { throw Self.failed(writer.error, "Joining failed") }
    written = true
  }

  func cancel(_ done: @escaping () -> Void) {
    lock.lock()
    cancelled = true
    lock.unlock()
    queue.async {
      self.lock.lock()
      let finished = self.closed
      self.closed = true
      self.lock.unlock()
      if !finished {
        if let writer = self.open?.writer, writer.status == .writing { writer.cancelWriting() }
        self.open = nil
        self.segments = []
        try? FileManager.default.removeItem(at: self.folder)
        try? FileManager.default.removeItem(at: self.config.output)
      }
      done()
    }
  }
}

/// Where a joined film's pictures go, in frames.
enum HudaVideoJoin {
  /// How many of [times] (picture numbers in decoding order) form the
  /// longest complete run from the start: after it, every picture below its
  /// length is there and none above.
  static func closedRun(_ times: [Int]) -> Int {
    var highest = -1
    var best = 0
    for (i, time) in times.enumerated() {
      if time < 0 { return best }
      highest = max(highest, time)
      if highest == i { best = i + 1 }
    }
    return best
  }

  /// The decoding time of the [sample]th picture (in decoding order) of the
  /// segment starting at [start], when the encoder reorders by [delay]
  /// frames. One rule for every segment keeps it rising across joins.
  static func decodeFrame(start: Int, sample: Int, delay: Int) -> Int {
    start + sample - delay
  }
}

/// The segments' compressed pictures one after another, timed from the
/// film's start.
private struct HudaSegmentReader {
  let segments: [(url: URL, frames: Int)]
  let fps: Int32
  /// The most frames an encoder here holds back for reordering.
  private static let delay = 2

  private var index = -1
  private var start = 0
  private var sample = 0
  private var reader: AVAssetReader?
  private var output: AVAssetReaderTrackOutput?

  init(segments: [(url: URL, frames: Int)], fps: Int32) {
    self.segments = segments
    self.fps = fps
  }

  mutating func next() throws -> CMSampleBuffer? {
    while true {
      if index >= 0, sample < segments[index].frames {
        guard let read = output?.copyNextSampleBuffer() else {
          throw HudaVideoError(
            code: "codec",
            message: "Segment \(index) ends at \(sample) of \(segments[index].frames): "
              + "\(reader?.error.map { "\($0)" } ?? "no error").")
        }
        if CMSampleBufferGetNumSamples(read) == 0 { continue }
        return try retimed(read)
      }
      if index >= 0 {
        reader?.cancelReading()
        start += segments[index].frames
      }
      index += 1
      guard index < segments.count else { return nil }
      sample = 0
      let asset = AVURLAsset(url: segments[index].url)
      guard let track = asset.tracks(withMediaType: .video).first else {
        throw HudaVideoError(code: "codec", message: "Segment \(index) has no picture.")
      }
      let made = try AVAssetReader(asset: asset)
      let pictures = AVAssetReaderTrackOutput(track: track, outputSettings: nil)
      pictures.alwaysCopiesSampleData = false
      made.add(pictures)
      guard made.startReading() else {
        throw HudaVideoError(
          code: "codec", message: "Segment \(index) can't be read: "
            + "\(made.error.map { "\($0)" } ?? "unknown").")
      }
      reader = made
      output = pictures
    }
  }

  private mutating func retimed(_ read: CMSampleBuffer) throws -> CMSampleBuffer {
    guard CMSampleBufferGetNumSamples(read) == 1 else {
      throw HudaVideoError(code: "codec", message: "A segment holds grouped pictures.")
    }
    let shown = CMSampleBufferGetPresentationTimeStamp(read)
    let frame = Int((shown.seconds * Double(fps)).rounded())
    let decode = HudaVideoJoin.decodeFrame(start: start, sample: sample, delay: Self.delay)
    var timing = CMSampleTimingInfo(
      duration: CMTime(value: 1, timescale: fps),
      presentationTimeStamp: CMTime(value: CMTimeValue(start + frame), timescale: fps),
      decodeTimeStamp: CMTime(value: CMTimeValue(decode), timescale: fps))
    var copy: CMSampleBuffer?
    let status = CMSampleBufferCreateCopyWithNewTiming(
      allocator: kCFAllocatorDefault, sampleBuffer: read, sampleTimingEntryCount: 1,
      sampleTimingArray: &timing, sampleBufferOut: &copy)
    guard status == noErr, let copy else {
      throw HudaVideoError(code: "codec", message: "Retiming failed (\(status)).")
    }
    sample += 1
    return copy
  }
}

/// The film's sound as 44.1 kHz stereo float PCM: each clip decoded
/// (AVAudioFile: MP3, M4A), resampled by AVAudioConverter, placed at its
/// offset and mixed over silence for the full duration. Streams in 4096-frame
/// chunks so a whole-surah film stays small in memory. Session queue only.
private final class HudaAudioTimeline {
  static let rate = 44_100.0
  static let chunk = 4096

  static var aacSettings: [String: Any] {
    var layout = AudioChannelLayout()
    layout.mChannelLayoutTag = kAudioChannelLayoutTag_Stereo
    return [
      AVFormatIDKey: kAudioFormatMPEG4AAC,
      AVSampleRateKey: rate,
      AVNumberOfChannelsKey: 2,
      AVEncoderBitRateKey: 128_000,
      AVChannelLayoutKey: Data(bytes: &layout, count: MemoryLayout<AudioChannelLayout>.size),
    ]
  }

  static func probe(_ url: URL) throws {
    do {
      _ = try AVAudioFile(forReading: url)
    } catch {
      throw HudaVideoError(
        code: "audio_unreadable", message: "Can't read \(url.lastPathComponent): \(error)")
    }
  }

  private let total: Int64
  private var position: Int64 = 0
  private var sources: [HudaClipSource]
  private let format: CMAudioFormatDescription
  private var mix = [Float](repeating: 0, count: chunk * 2)

  var isDone: Bool { position >= total }
  var seconds: Double { Double(position) / Self.rate }

  init(clips: [(url: URL, at: Double)], duration: Double) throws {
    total = Int64((duration * Self.rate).rounded())
    sources = clips
      .map { HudaClipSource(url: $0.url, start: Int64(($0.at * Self.rate).rounded())) }
      .filter { $0.start < Int64((duration * Self.rate).rounded()) }
      .sorted { $0.start < $1.start }
    var description = AudioStreamBasicDescription(
      mSampleRate: Self.rate,
      mFormatID: kAudioFormatLinearPCM,
      mFormatFlags: kAudioFormatFlagIsFloat | kAudioFormatFlagIsPacked,
      mBytesPerPacket: 8, mFramesPerPacket: 1, mBytesPerFrame: 8,
      mChannelsPerFrame: 2, mBitsPerChannel: 32, mReserved: 0)
    var layout = AudioChannelLayout()
    layout.mChannelLayoutTag = kAudioChannelLayoutTag_Stereo
    var made: CMAudioFormatDescription?
    let status = CMAudioFormatDescriptionCreate(
      allocator: kCFAllocatorDefault, asbd: &description,
      layoutSize: MemoryLayout<AudioChannelLayout>.size, layout: &layout,
      magicCookieSize: 0, magicCookie: nil, extensions: nil, formatDescriptionOut: &made)
    guard status == noErr, let made else {
      throw HudaVideoError(code: "encoder_unavailable", message: "PCM format failed (\(status)).")
    }
    format = made
  }

  /// The next chunk, or nil at the end.
  func next() throws -> CMSampleBuffer? {
    guard position < total else { return nil }
    let frames = Int(min(Int64(Self.chunk), total - position))
    let end = position + Int64(frames)
    for i in 0..<(frames * 2) { mix[i] = 0 }
    try mix.withUnsafeMutableBufferPointer { pointer in
      for source in sources {
        if source.start >= end { break }
        if source.finished { continue }
        let skip = source.start > position ? Int(source.start - position) : 0
        try source.mix(into: pointer.baseAddress!, skip: skip, frames: frames - skip)
      }
    }
    for i in 0..<(frames * 2) { mix[i] = min(max(mix[i], -1), 1) }

    let bytes = frames * 8
    var block: CMBlockBuffer?
    var status = CMBlockBufferCreateWithMemoryBlock(
      allocator: kCFAllocatorDefault, memoryBlock: nil, blockLength: bytes,
      blockAllocator: kCFAllocatorDefault, customBlockSource: nil, offsetToData: 0,
      dataLength: bytes, flags: kCMBlockBufferAssureMemoryNowFlag, blockBufferOut: &block)
    guard status == kCMBlockBufferNoErr, let block else {
      throw HudaVideoError(code: "codec", message: "Audio block failed (\(status)).")
    }
    status = mix.withUnsafeBytes { raw in
      CMBlockBufferReplaceDataBytes(
        with: raw.baseAddress!, blockBuffer: block, offsetIntoDestination: 0, dataLength: bytes)
    }
    guard status == kCMBlockBufferNoErr else {
      throw HudaVideoError(code: "codec", message: "Audio copy failed (\(status)).")
    }
    var sample: CMSampleBuffer?
    status = CMAudioSampleBufferCreateReadyWithPacketDescriptions(
      allocator: kCFAllocatorDefault, dataBuffer: block, formatDescription: format,
      sampleCount: frames,
      presentationTimeStamp: CMTime(value: position, timescale: CMTimeScale(Self.rate)),
      packetDescriptions: nil, sampleBufferOut: &sample)
    guard status == noErr, let sample else {
      throw HudaVideoError(code: "codec", message: "Audio sample failed (\(status)).")
    }
    position = end
    if position >= total { release() }
    return sample
  }

  func release() {
    for source in sources { source.release() }
  }
}

/// One clip, decoded and converted in order, 4096 frames at a time.
private final class HudaClipSource {
  let start: Int64
  private let url: URL
  private(set) var finished = false
  private var file: AVAudioFile?
  private var converter: AVAudioConverter?
  private var outputFormat: AVAudioFormat?
  private var fileEnded = false
  private var readError: Error?
  private var left: [Float] = []
  private var right: [Float] = []
  private var head = 0

  init(url: URL, start: Int64) {
    self.url = url
    self.start = start
  }

  private func open() throws {
    do {
      let file = try AVAudioFile(forReading: url, commonFormat: .pcmFormatFloat32, interleaved: false)
      let input = file.processingFormat
      self.file = file
      if input.sampleRate != HudaAudioTimeline.rate {
        guard
          let output = AVAudioFormat(
            commonFormat: .pcmFormatFloat32, sampleRate: HudaAudioTimeline.rate,
            channels: input.channelCount, interleaved: false),
          let converter = AVAudioConverter(from: input, to: output)
        else {
          throw HudaVideoError(
            code: "audio_unreadable", message: "Can't resample \(url.lastPathComponent).")
        }
        converter.sampleRateConverterQuality = AVAudioQuality.max.rawValue
        self.converter = converter
        self.outputFormat = output
      }
    } catch let error as HudaVideoError {
      throw error
    } catch {
      throw HudaVideoError(
        code: "audio_unreadable", message: "Can't decode \(url.lastPathComponent): \(error)")
    }
  }

  /// Adds up to [frames] frames into the interleaved stereo [mix], from
  /// frame [skip].
  func mix(into mix: UnsafeMutablePointer<Float>, skip: Int, frames: Int) throws {
    if finished { return }
    if file == nil { try open() }
    var done = 0
    while done < frames {
      if head >= left.count {
        if try !refill() {
          release()
          return
        }
        continue
      }
      let count = min(frames - done, left.count - head)
      left.withUnsafeBufferPointer { l in
        right.withUnsafeBufferPointer { r in
          for k in 0..<count {
            let at = (skip + done + k) * 2
            mix[at] += l[head + k]
            mix[at + 1] += r[head + k]
          }
        }
      }
      head += count
      done += count
    }
  }

  private func refill() throws -> Bool {
    guard let file else { return false }
    let buffer: AVAudioPCMBuffer
    if let converter, let outputFormat {
      guard
        let out = AVAudioPCMBuffer(
          pcmFormat: outputFormat, frameCapacity: AVAudioFrameCount(HudaAudioTimeline.chunk))
      else { return false }
      var error: NSError?
      let status = converter.convert(to: out, error: &error) { packets, inputStatus in
        if self.fileEnded {
          inputStatus.pointee = .endOfStream
          return nil
        }
        guard
          let input = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: packets)
        else {
          inputStatus.pointee = .endOfStream
          return nil
        }
        do {
          try file.read(into: input, frameCount: packets)
        } catch {
          self.readError = error
          self.fileEnded = true
          inputStatus.pointee = .endOfStream
          return nil
        }
        if input.frameLength == 0 {
          self.fileEnded = true
          inputStatus.pointee = .endOfStream
          return nil
        }
        inputStatus.pointee = .haveData
        return input
      }
      if status == .error {
        throw HudaVideoError(
          code: "audio_unreadable",
          message: "Can't convert \(url.lastPathComponent): \(error.map { "\($0)" } ?? "")")
      }
      buffer = out
    } else {
      guard
        let out = AVAudioPCMBuffer(
          pcmFormat: file.processingFormat,
          frameCapacity: AVAudioFrameCount(HudaAudioTimeline.chunk))
      else { return false }
      do {
        try file.read(into: out, frameCount: AVAudioFrameCount(HudaAudioTimeline.chunk))
      } catch {
        readError = error
      }
      buffer = out
    }
    if let readError, buffer.frameLength == 0, file.framePosition < file.length {
      throw HudaVideoError(
        code: "audio_unreadable", message: "Can't read \(url.lastPathComponent): \(readError)")
    }
    let count = Int(buffer.frameLength)
    guard count > 0, let channels = buffer.floatChannelData else { return false }
    let l = channels[0]
    let r = buffer.format.channelCount > 1 ? channels[1] : channels[0]
    left = Array(UnsafeBufferPointer(start: l, count: count))
    right = Array(UnsafeBufferPointer(start: r, count: count))
    head = 0
    return true
  }

  func release() {
    finished = true
    file = nil
    converter = nil
    left = []
    right = []
  }
}
