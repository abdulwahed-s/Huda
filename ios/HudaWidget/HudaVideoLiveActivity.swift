// The video render job's Live Activity (phase 4c; spec M3.2 shots n4–n9):
// the Lock Screen card and the Dynamic Island (compact, minimal, expanded).
// The poster is the video's cover, painted in as the video is made (grey
// below, colour above). Words come from the app (Dart) in its language.
// Data and intents: HudaVideoActivityShared.swift.

#if canImport(ActivityKit) && os(iOS)
  import ActivityKit
  import AppIntents
  import SwiftUI
  import WidgetKit

  /// The app palette's night chrome and details, which Huda keeps in the App
  /// Group (`HudaNightPalette`); teal before its first sync. Read each time a
  /// view draws, so the card follows a palette changed while a video is made.
  private enum VideoInk {
    static var chromeA: Color { color("chromeEnd", 0x114642) }
    static var chromeB: Color { color("chrome", 0x0B2D2B) }
    static var gilt: Color { color("gilt", 0xDECB7C) }

    private static func color(_ key: String, _ fallback: UInt) -> Color {
      Color(hex: HudaNightPalette.rgb(key) ?? fallback)
    }
    static let track = Color.white.opacity(0.2)
  }

  @available(iOS 16.1, *)
  struct HudaVideoLiveActivity: Widget {
    var body: some WidgetConfiguration {
      ActivityConfiguration(for: HudaVideoAttributes.self) { context in
        HudaVideoLockView(attributes: context.attributes, state: context.state)
          .activityBackgroundTint(VideoInk.chromeB)
          .activitySystemActionForegroundColor(VideoInk.gilt)
      } dynamicIsland: { context in
        let state = context.state
        let attributes = context.attributes
        return DynamicIsland {
          DynamicIslandExpandedRegion(.leading) {
            HudaVideoPoster(job: attributes.job, state: state, width: 50, height: 89, radius: 9)
              .padding(.leading, 4)
          }
          DynamicIslandExpandedRegion(.center) {
            VStack(alignment: .leading, spacing: 2) {
              Text(state.headline)
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(.white)
                .lineLimit(1)
              Text(attributes.subject)
                .font(.system(size: 13.5))
                .foregroundColor(.white.opacity(0.72))
                .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
          }
          DynamicIslandExpandedRegion(.trailing) {
            HudaVideoMark(size: 22)
          }
          DynamicIslandExpandedRegion(.bottom) {
            HudaVideoFooter(attributes: attributes, state: state, island: true)
              .padding(.leading, 62)
          }
        } compactLeading: {
          HudaVideoPoster(job: attributes.job, state: state, width: 24, height: 24, radius: 6, square: true)
        } compactTrailing: {
          HudaVideoCompactTrailing(state: state)
        } minimal: {
          HudaVideoRing(state: state, size: 22) {
            HudaVideoPoster(job: attributes.job, state: state, width: 15, height: 15, radius: 7.5, square: true)
          }
        }
        .keylineTint(VideoInk.gilt)
      }
    }
  }

  /// The Lock Screen card (n4 making, n5 paused, n6 ready).
  @available(iOS 16.1, *)
  private struct HudaVideoLockView: View {
    let attributes: HudaVideoAttributes
    let state: HudaVideoAttributes.ContentState

    var body: some View {
      HStack(alignment: .top, spacing: 14) {
        HudaVideoPoster(job: attributes.job, state: state, width: 50, height: 89, radius: 8)
        VStack(alignment: .leading, spacing: 0) {
          HStack(alignment: .top) {
            Text(state.headline)
              .font(.system(size: 16, weight: .semibold))
              .foregroundColor(.white)
              .lineLimit(1)
            Spacer(minLength: 6)
            HudaVideoMark(size: 20)
          }
          Text(attributes.subject)
            .font(.system(size: 13.5))
            .foregroundColor(.white.opacity(0.72))
            .lineLimit(1)
            .padding(.top, 2)
          Spacer(minLength: 6)
          HudaVideoFooter(attributes: attributes, state: state, island: false)
        }
        .frame(height: 89)
      }
      .padding(EdgeInsets(top: 14, leading: 14, bottom: 14, trailing: 16))
      .background(
        LinearGradient(colors: [VideoInk.chromeA, VideoInk.chromeB],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
      )
      .overlay(
        ContainerRelativeShape().strokeBorder(VideoInk.gilt.opacity(0.22), lineWidth: 1)
      )
    }
  }

  /// Under the words: the bar and the time left (or "Open Huda to
  /// continue"), Cancel in the expanded island; Share once ready.
  @available(iOS 16.1, *)
  private struct HudaVideoFooter: View {
    let attributes: HudaVideoAttributes
    let state: HudaVideoAttributes.ContentState
    let island: Bool

    var body: some View {
      if state.stage == "done" {
        HStack {
          shareButton
          Spacer(minLength: 0)
          if !state.status.isEmpty {
            Text(state.status)
              .font(.system(size: 12.5, weight: .medium))
              .foregroundColor(.white.opacity(0.72))
          }
        }
      } else {
        VStack(alignment: .leading, spacing: 7) {
          HudaVideoBar(state: state)
          HStack(spacing: 4) {
            if state.stage == "paused" {
              Image(systemName: "pause.fill")
                .font(.system(size: 10, weight: .bold))
                .foregroundColor(VideoInk.gilt)
              Text(state.status)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundColor(.white.opacity(0.8))
                .lineLimit(1)
              Spacer(minLength: 0)
            } else {
              Spacer(minLength: 0)
              Text(state.status)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundColor(VideoInk.gilt)
                .lineLimit(1)
            }
          }
          if island {
            HStack {
              Spacer(minLength: 0)
              cancelButton
            }
          }
        }
      }
    }

    @ViewBuilder private var shareButton: some View {
      let label = Text(attributes.share)
        .font(.system(size: 13.5, weight: .semibold))
        .foregroundColor(VideoInk.gilt)
        .padding(.horizontal, 14)
        .padding(.vertical, 5)
        .background(Capsule().fill(VideoInk.gilt.opacity(0.2)))
      if #available(iOS 17.0, *) {
        Button(intent: HudaVideoShareIntent(job: attributes.job)) { label }
          .buttonStyle(.plain)
          .accessibilityLabel(Text(verbatim: attributes.share))
      } else {
        // iOS 16: a tap on the activity opens Huda on the result.
        label
      }
    }

    @ViewBuilder private var cancelButton: some View {
      if #available(iOS 17.0, *), state.stage != "done" {
        Button(intent: HudaVideoCancelIntent(job: attributes.job)) {
          Text(attributes.cancel)
            .font(.system(size: 14, weight: .semibold))
            .foregroundColor(.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 7)
            .background(Capsule().fill(Color.white.opacity(0.14)))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: attributes.cancel))
      }
    }
  }

  /// The bar: one track, or one per part when the video is split.
  @available(iOS 16.1, *)
  private struct HudaVideoBar: View {
    let state: HudaVideoAttributes.ContentState

    var body: some View {
      let progress = max(0, state.progress)
      let fill = state.stage == "paused" ? VideoInk.gilt.opacity(0.45) : VideoInk.gilt
      GeometryReader { proxy in
        let compact = state.segments.isEmpty || CGFloat(state.segments.count) * 5 > proxy.size.width
        let segments = compact ? [1.0] : state.segments
        let gaps = CGFloat(segments.count - 1) * 3
        let width = max(0, proxy.size.width - gaps)
        HStack(spacing: 3) {
          ForEach(Array(segments.enumerated()), id: \.offset) { index, share in
            let start = segments.prefix(index).reduce(0, +)
            let part = share > 0 ? min(max((progress - start) / share, 0), 1) : 0
            ZStack(alignment: .leading) {
              Capsule().fill(VideoInk.track)
              Capsule().fill(fill)
                .frame(width: width * CGFloat(share) * CGFloat(part))
            }
            .frame(width: width * CGFloat(share))
          }
        }
      }
      .frame(height: 5)
    }
  }

  /// n7: the percentage and a ring; a pause or a play glyph when it stops.
  @available(iOS 16.1, *)
  private struct HudaVideoCompactTrailing: View {
    let state: HudaVideoAttributes.ContentState

    var body: some View {
      switch state.stage {
      case "done":
        Image(systemName: "play.fill")
          .font(.system(size: 11, weight: .bold))
          .foregroundColor(VideoInk.gilt)
          .frame(width: 22, height: 22)
          .background(Circle().strokeBorder(VideoInk.gilt.opacity(0.7), lineWidth: 1.5))
      case "paused":
        HudaVideoRing(state: state, size: 20) {
          Image(systemName: "pause.fill")
            .font(.system(size: 8, weight: .bold))
            .foregroundColor(VideoInk.gilt)
        }
      default:
        HStack(spacing: 5) {
          if state.progress >= 0, let percent = state.percent {
            Text(verbatim: percent)
              .font(.system(size: 13, weight: .semibold).monospacedDigit())
              .foregroundColor(VideoInk.gilt)
          }
          HudaVideoRing(state: state, size: 20) { EmptyView() }
        }
      }
    }
  }

  /// A progress ring around [content] (n7, n8).
  @available(iOS 16.1, *)
  private struct HudaVideoRing<Content: View>: View {
    let state: HudaVideoAttributes.ContentState
    let size: CGFloat
    @ViewBuilder let content: () -> Content

    var body: some View {
      let value = state.stage == "done" ? 1 : max(0, state.progress)
      ZStack {
        Circle().stroke(Color.white.opacity(0.18), lineWidth: 2.6)
        Circle()
          .trim(from: 0, to: CGFloat(value))
          .stroke(VideoInk.gilt, style: StrokeStyle(lineWidth: 2.6, lineCap: .round))
          .rotationEffect(.degrees(-90))
        content()
      }
      .frame(width: size, height: size)
    }
  }

  /// The video's cover, painted in as it is made: grey below, colour above.
  @available(iOS 16.1, *)
  private struct HudaVideoPoster: View {
    let job: String
    let state: HudaVideoAttributes.ContentState
    let width: CGFloat
    let height: CGFloat
    let radius: CGFloat
    var square = false

    var body: some View {
      let reveal = state.stage == "done" ? 1 : max(0, state.progress)
      ZStack(alignment: .top) {
        if let image = Self.image(job: job, version: state.cover) {
          let picture = Image(uiImage: image)
            .resizable()
            .aspectRatio(contentMode: .fill)
            .frame(width: width, height: square ? width / 0.8 : height, alignment: .top)
            .offset(y: square ? -width * 0.06 : 0)
          ZStack(alignment: .top) {
            VideoInk.chromeB
            picture.grayscale(1).opacity(0.45)
            picture.mask(alignment: .top) {
              Rectangle().frame(height: height * CGFloat(reveal))
            }
          }
          .frame(width: width, height: height, alignment: .top)
          if state.stage == "done", !square, width >= 40 {
            Image(systemName: "play.fill")
              .font(.system(size: 11, weight: .bold))
              .foregroundColor(VideoInk.gilt)
              .frame(width: 28, height: 28)
              .background(Circle().fill(VideoInk.chromeB.opacity(0.78)))
              .overlay(Circle().strokeBorder(VideoInk.gilt.opacity(0.7), lineWidth: 1))
              .frame(maxHeight: .infinity)
          }
        } else {
          VideoInk.chromeA
          HudaVideoMark(size: min(width, height) * 0.6, plate: false)
            .frame(maxHeight: .infinity)
        }
      }
      .frame(width: width, height: height)
      .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
    }

    /// The cover the app wrote into the App Group (small: about 150 × 267).
    static func image(job: String, version: Int) -> UIImage? {
      guard version > 0, let url = HudaVideoCover.url(job: job) else { return nil }
      return UIImage(contentsOfFile: url.path)
    }
  }

  /// Huda's mark on its ink plate (the app icon's look).
  private struct HudaVideoMark: View {
    let size: CGFloat
    var plate = true

    var body: some View {
      Image("HudaLogo")
        .renderingMode(.template)
        .resizable()
        .aspectRatio(contentMode: .fit)
        .foregroundColor(VideoInk.gilt)
        .padding(plate ? size * 0.2 : 0)
        .frame(width: size, height: size)
        .background(
          RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
            .fill(plate ? Color(hex: 0x231F19) : .clear)
        )
    }
  }
#endif
