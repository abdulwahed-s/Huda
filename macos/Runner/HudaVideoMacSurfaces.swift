// macOS system surfaces for video render jobs (phase 4c; spec M3.2 n11),
// driven by `HudaVideoJobs` (`surface`, `dismissSurface`, `end`):
//
// - The Dock tile carries the job's progress: Huda's icon with a gilt bar
//   (segmented when the video is split, dimmed while paused). The plain icon
//   comes back when the job ends.
// - The menu-bar companion's popover gets a row at its top while a video is
//   made (title, subject, a gilt rule with a travelling diamond, time left,
//   Cancel), then "ready" with Share… for a while. The popover's own
//   activation behaviour is untouched: links only reveal the main window, as
//   its Settings link does.
//
// ActivityKit doesn't exist on macOS; the done notification (with the cover
// attached) is HudaVideoJobs' `notify`.

import AppKit
import SwiftUI

/// The popover's video row (PrayerMenuBarController.video).
struct PrayerMenuVideoRow: Equatable {
  let job: String
  /// waiting | preparing | making | paused | done
  let stage: String
  let headline: String
  let subject: String
  let status: String
  /// 0–1, or nil while indeterminate.
  let progress: Double?
  let segments: [Double]
  let coverPath: String?
  let cancel: String
  let share: String

  var active: Bool { stage != "done" }
}

final class HudaVideoMacSurfaces {
  static let shared = HudaVideoMacSurfaces()

  /// To Dart: `cancelRequested`, `open`.
  var onCancel: ((String) -> Void)?
  var onOpen: ((String, String) -> Void)?

  private var dockJob: String?
  private var dockView: HudaVideoDockView?
  private var readyTimer: Timer?

  private var menu: PrayerMenuBarController? { (NSApp.delegate as? AppDelegate)?.prayerMenuBar }

  func surface(_ map: [String: Any]) {
    guard let job = map["job"] as? String, !job.isEmpty,
      let stage = map["stage"] as? String else { return }
    let permille = (map["progress"] as? NSNumber)?.doubleValue ?? -1
    let progress: Double? = permille < 0 ? nil : permille / 1000
    let segments = (map["segments"] as? [NSNumber])?.map { $0.doubleValue / 1000 } ?? [1]
    let active = ["waiting", "preparing", "making", "paused"].contains(stage)
    let labels = map["labels"] as? [String: Any] ?? [:]

    // The Dock.
    if active {
      showDock(job: job, progress: progress ?? 0, segments: segments, paused: stage == "paused")
    } else if dockJob == job {
      clearDock()
    }

    // The popover.
    let current = menu?.video
    if active || stage == "done" {
      if stage == "done", current?.job != job { return }
      readyTimer?.invalidate()
      readyTimer = nil
      menu?.setVideo(PrayerMenuVideoRow(
        job: job,
        stage: stage,
        headline: map["headline"] as? String ?? "",
        subject: map["subject"] as? String ?? "",
        status: map["status"] as? String ?? "",
        progress: stage == "done" ? 1 : progress,
        segments: segments,
        coverPath: map["cover"] as? String,
        cancel: labels["cancel"] as? String ?? "Cancel",
        share: labels["share"] as? String ?? "Share"
      ))
      if stage == "done" {
        // The ready row stays a while, then the popover is the prayers' again.
        readyTimer = Timer.scheduledTimer(withTimeInterval: 30 * 60, repeats: false) { [weak self] _ in
          self?.dismiss(job: job)
        }
      }
    } else if current?.job == job {
      menu?.setVideo(nil)
    }
  }

  func dismiss(job: String) {
    if menu?.video?.job == job {
      readyTimer?.invalidate()
      readyTimer = nil
      menu?.setVideo(nil)
    }
    if dockJob == job { clearDock() }
  }

  /// The queue is empty: no Dock progress may remain.
  func end() {
    clearDock()
    if let row = menu?.video, row.active { menu?.setVideo(nil) }
  }

  /// A popover link: Cancel, Share… or the row itself.
  func perform(job: String, action: String) {
    if action == "cancel" {
      onCancel?(job)
    } else {
      onOpen?(job, action)
    }
  }

  // MARK: Dock

  private func showDock(job: String, progress: Double, segments: [Double], paused: Bool) {
    let tile = NSApp.dockTile
    let view: HudaVideoDockView
    if let dockView, tile.contentView === dockView {
      view = dockView
    } else {
      view = HudaVideoDockView(frame: NSRect(origin: .zero, size: tile.size))
      dockView = view
      tile.contentView = view
    }
    dockJob = job
    view.progress = progress
    view.segments = segments
    view.paused = paused
    if let menu { view.gilt = menu.darkTokens.gilt }
    tile.display()
  }

  private func clearDock() {
    dockJob = nil
    if NSApp.dockTile.contentView != nil {
      NSApp.dockTile.contentView = nil
      NSApp.dockTile.display()
    }
    dockView = nil
  }
}

/// Huda's Dock icon with the job's bar along its foot (spec n11's Dock).
final class HudaVideoDockView: NSView {
  var progress: Double = 0
  var segments: [Double] = [1]
  var paused = false

  /// The palette's details on the dark bar.
  var gilt = PrayerMenuTokens.fallbackDark.gilt

  override func draw(_ dirtyRect: NSRect) {
    let bounds = self.bounds
    NSApp.applicationIconImage?.draw(in: bounds)
    // The bar: an ink capsule with a fine light edge, the gilt inside.
    let inset = bounds.width * 6 / 52
    let height = max(6, bounds.height * 8 / 52)
    let bar = NSRect(x: bounds.minX + inset, y: bounds.minY + inset,
                     width: bounds.width - inset * 2, height: height)
    let plate = NSBezierPath(roundedRect: bar, xRadius: height / 2, yRadius: height / 2)
    NSColor.black.withAlphaComponent(0.55).setFill()
    plate.fill()
    NSColor.white.withAlphaComponent(0.5).setStroke()
    plate.lineWidth = max(0.6, bounds.width / 160)
    plate.stroke()
    let pad = max(1.5, height * 0.19)
    let inner = bar.insetBy(dx: pad, dy: pad)
    let parts = segments.isEmpty || CGFloat(segments.count) * 4 > inner.width ? [1] : segments
    let gap = parts.count > 1 ? max(1.5, inner.width * 0.02) : 0
    let usable = inner.width - gap * CGFloat(parts.count - 1)
    var x = inner.minX
    var start = 0.0
    let tone = NSColor(srgbRed: gilt.red, green: gilt.green, blue: gilt.blue, alpha: 1)
    let fill = paused ? tone.withAlphaComponent(0.45) : tone
    for share in parts {
      let width = usable * CGFloat(share)
      let done = share > 0 ? min(max((progress - start) / share, 0), 1) : 0
      if done > 0 {
        let rect = NSRect(x: x, y: inner.minY, width: min(width, max(inner.height, width * CGFloat(done))),
                          height: inner.height)
        fill.setFill()
        NSBezierPath(roundedRect: rect, xRadius: inner.height / 2, yRadius: inner.height / 2).fill()
      }
      x += width + gap
      start += share
    }
  }
}

/// The popover's video row, in the popover's grammar: Amiri, a gilt rule
/// that is the progress with a diamond travelling on it, and a quiet
/// underlined link.
struct PrayerMenuVideoLine: View {
  let row: PrayerMenuVideoRow
  let strong: Color
  let soft: Color
  let ornament: Color
  let outline: Color
  let font: (CGFloat, Bool) -> Font
  let action: (String) -> Void

  var body: some View {
    HStack(alignment: .top, spacing: 10) {
      PrayerMenuVideoPoster(path: row.coverPath, reveal: row.progress ?? 0)
        .frame(width: 26, height: 46)
        .padding(.top, 3)
        .accessibilityHidden(true)
      VStack(alignment: .leading, spacing: 0) {
        // The row's tap opens the video; VoiceOver gets it as a button here.
        VStack(alignment: .leading, spacing: 0) {
          Text(row.headline).font(font(15, true)).foregroundColor(strong).lineLimit(1)
          Text(row.subject).font(font(13, false)).foregroundColor(soft).lineLimit(1)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { action("open") }
        if row.active {
          rule.frame(height: 10).padding(.top, 6).accessibilityHidden(true)
        }
        HStack(spacing: 6) {
          Text(row.status).font(font(12.5, false)).foregroundColor(soft).lineLimit(1)
          Spacer(minLength: 6)
          Button { action(row.active ? "cancel" : "share") } label: {
            Text(row.active ? row.cancel : "\(row.share)…")
              .font(font(13, true)).underline().foregroundColor(strong)
          }
          .buttonStyle(.plain)
        }
        .padding(.top, 4)
      }
    }
    .contentShape(Rectangle())
    .onTapGesture { action("open") }
    .padding(.bottom, 12)
    .overlay(Rectangle().fill(outline).frame(height: 1), alignment: .bottom)
    .padding(.bottom, 12)
  }

  /// The rule: a hairline, the gilt drawn to the progress (by part when
  /// split), a diamond where it is.
  private var rule: some View {
    GeometryReader { proxy in
      let width = proxy.size.width
      let parts = row.segments.isEmpty || CGFloat(row.segments.count) * 5 > width ? [1.0] : row.segments
      let gap: CGFloat = parts.count > 1 ? 3 : 0
      let usable = width - gap * CGFloat(parts.count - 1)
      let progress = row.progress ?? 0
      let dimmed = row.stage == "paused"
      ZStack(alignment: .leading) {
        ForEach(Array(parts.enumerated()), id: \.offset) { index, share in
          let start = parts.prefix(index).reduce(0, +)
          let x = usable * CGFloat(start) + gap * CGFloat(index)
          let length = usable * CGFloat(share)
          let done = share > 0 ? min(max((progress - start) / share, 0), 1) : 0
          Rectangle().fill(soft.opacity(0.3)).frame(width: length, height: 1).offset(x: x)
          Rectangle().fill(ornament.opacity(dimmed ? 0.5 : 1))
            .frame(width: length * CGFloat(done), height: 1.4).offset(x: x)
        }
        if row.progress != nil {
          let total = parts.reduce(0, +)
          let index = parts.indices.last(where: { parts.prefix($0).reduce(0, +) <= progress }) ?? 0
          let x = usable * CGFloat(min(progress, total)) + gap * CGFloat(index)
          Rectangle().fill(ornament.opacity(dimmed ? 0.5 : 1))
            .frame(width: 6, height: 6)
            .rotationEffect(.degrees(45))
            .offset(x: max(0, min(width - 6, x - 3)))
        }
      }
      .frame(height: 10)
    }
  }
}

/// The cover, painted in to the progress: faint pencil below, colour above.
private struct PrayerMenuVideoPoster: View {
  let path: String?
  let reveal: Double

  var body: some View {
    GeometryReader { proxy in
      ZStack(alignment: .top) {
        Color(red: 0.96, green: 0.93, blue: 0.86)
        if let path, let image = NSImage(contentsOfFile: path) {
          let picture = Image(nsImage: image).resizable().aspectRatio(contentMode: .fill)
            .frame(width: proxy.size.width, height: proxy.size.height)
          picture.saturation(0).opacity(0.4)
          picture.mask(
            VStack(spacing: 0) {
              Rectangle().frame(height: proxy.size.height * CGFloat(min(max(reveal, 0), 1)))
              Spacer(minLength: 0)
            }
          )
        }
      }
    }
    .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
  }
}
