import CoreText
import SwiftUI
import WidgetKit
#if os(macOS)
import AppKit
typealias WidgetTextFont = NSFont
private extension NSFont {
    var lineHeight: CGFloat { ceil(ascender - descender + leading) }
}
#else
import UIKit
typealias WidgetTextFont = UIFont
#endif

struct HudaWidgetEntry: TimelineEntry {
    let date: Date
    let snapshot: QuranWidgetSnapshot
}

struct HudaWidgetProvider: TimelineProvider {
    #if os(macOS)
    private static let futureEntryCount = 1
    #else
    private static let futureEntryCount = 8
    #endif

    func placeholder(in context: Context) -> HudaWidgetEntry {
        registerWidgetFonts()
        return HudaWidgetEntry(
            date: Date(),
            snapshot: WidgetDataLoader.snapshot(size: context.family.quranWidgetSize)
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (HudaWidgetEntry) -> Void) {
        registerWidgetFonts()
        completion(
            HudaWidgetEntry(
                date: Date(),
                snapshot: WidgetDataLoader.snapshot(size: context.family.quranWidgetSize)
            )
        )
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<HudaWidgetEntry>) -> Void) {
        registerWidgetFonts()
        let now = Date()
        let calendar = Calendar(identifier: .gregorian)
        let nextHour =
            calendar.dateInterval(of: .hour, for: now)?.end
                ?? now.addingTimeInterval(3600)
        let size = context.family.quranWidgetSize
        var entries = [
            HudaWidgetEntry(
                date: now,
                snapshot: WidgetDataLoader.snapshot(at: now, size: size)
            ),
        ]
        for hourOffset in 0 ..< Self.futureEntryCount {
            guard let date = calendar.date(byAdding: .hour, value: hourOffset, to: nextHour) else {
                continue
            }
            entries.append(
                HudaWidgetEntry(
                    date: date,
                    snapshot: WidgetDataLoader.snapshot(at: date, size: size)
                )
            )
        }
        #if os(macOS)
        // Refresh the palette even if WidgetKit defers an explicit reload from
        // the app. The next-hour entry still rotates the verse on schedule.
        completion(Timeline(entries: entries, policy: .after(now.addingTimeInterval(30 * 60))))
        #else
        completion(Timeline(entries: entries, policy: .atEnd))
        #endif
    }

    private func registerWidgetFonts() {
        #if os(macOS)
        MacWidgetFonts.register()
        #endif
    }
}

private extension WidgetFamily {
    var quranWidgetSize: QuranWidgetSize {
        switch self {
        case .systemLarge:
            .large
        case .systemMedium:
            .medium
        default:
            .small
        }
    }
}

// MARK: - The view: gilt strapwork (owner pick, 2026-12-10)

/// The surah's pattern carved as gilt-edged strapwork fills the widget; the
/// ayah sits in a scalloped 12-lobed medallion opened in it and ends in its
/// rosette; the surah's name sits once, in a cartouche on the crown. Mirrors
/// `QuranWidgetRenderer.kt` and the Flutter preview (`quran_widget_preview.dart`),
/// with geometry from `quran_widget_style.dart`.
struct HudaWidgetEntryView: View {
    let entry: HudaWidgetEntry

    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var renderingMode
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            let frame = QuranStrapGeometry.frame(size: size, family: family.quranStrapFamily)
            let colors = entry.snapshot.colors.resolve(dark: isDark)
            let text = QuranStrapTextLayout.fit(
                snapshot: entry.snapshot,
                frame: frame,
                family: family.quranStrapFamily
            )
            ZStack {
                QuranStrapOrnament(
                    pattern: entry.snapshot.pattern,
                    frame: frame,
                    colors: colors,
                    fullColor: isFullColor,
                    cartouche: entry.snapshot.surahName.map { name in
                        let size = QuranStrapCartouche.size(name: name, language: entry.snapshot.appLanguage)
                        return CGRect(
                            x: frame.crown.x - size.width / 2,
                            y: frame.crown.y - size.height / 2,
                            width: size.width,
                            height: size.height
                        )
                    }
                )

                VStack(spacing: text.gap) {
                    ayahText(text: text, colors: colors)
                    if let translation = text.translation {
                        Text(translation)
                            .font(.system(
                                size: text.translationSize,
                                weight: entry.snapshot.translationBold ? .bold : .regular
                            ))
                            .lineSpacing(text.translationLineSpacing)
                            .foregroundStyle(isFullColor ? colors.translation : Color.primary.opacity(0.72))
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .environment(
                                \.layoutDirection,
                                entry.snapshot.translationLanguage == "ur" ? .rightToLeft : .leftToRight
                            )
                    }
                }
                .frame(width: frame.text.width, height: frame.text.height)
                .position(x: frame.text.midX, y: frame.text.midY)

                if let name = entry.snapshot.surahName {
                    QuranStrapCartouche(
                        name: name,
                        language: entry.snapshot.appLanguage,
                        colors: colors,
                        fullColor: isFullColor
                    )
                    .position(frame.crown)
                }
            }
            .frame(width: size.width, height: size.height)
        }
        .widgetURL(URL(string: "huda://quran?homeWidget"))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabel)
    }

    private var isFullColor: Bool { renderingMode == .fullColor }

    private var isDark: Bool {
        switch entry.snapshot.appearance {
        case "dark": true
        case "light": false
        default: colorScheme == .dark
        }
    }

    @ViewBuilder
    private func ayahText(text: QuranStrapTextLayout, colors: QuranWidgetColorSet) -> some View {
        let rosetteColor = isFullColor ? colors.rosette : Color.primary
        let ayah = Text(entry.snapshot.verse.arabic + "\u{00A0}")
            .font(.custom(text.ayahFontName, size: text.ayahSize))
            .foregroundColor(isFullColor ? colors.ayah : .primary)
        let line: Text = {
            if let mark = QuranRosetteMark.image(number: entry.snapshot.verse.ayah, size: text.rosetteSize) {
                return ayah + Text(mark).foregroundColor(rosetteColor).baselineOffset(-text.ayahSize * 0.18)
            }
            return ayah
        }()
        line
            .lineSpacing(text.ayahLineSpacing)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .environment(\.layoutDirection, .rightToLeft)
    }

    private var accessibilityLabel: String {
        [entry.snapshot.verse.arabic, entry.snapshot.translation, entry.snapshot.surahName]
            .compactMap { $0 }
            .joined(separator: ". ")
    }
}

/// The ground under everything: the palette's field. The system removes it in
/// tinted and clear modes, where the ornament draws as lines.
private struct QuranStrapBackground: View {
    let snapshot: QuranWidgetSnapshot

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let dark: Bool = {
            switch snapshot.appearance {
            case "dark": return true
            case "light": return false
            default: return colorScheme == .dark
            }
        }()
        let colors = snapshot.colors.resolve(dark: dark)
        LinearGradient(
            colors: [colors.field, colors.fieldEnd],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

private extension WidgetFamily {
    var quranStrapFamily: QuranStrapFamily {
        switch self {
        case .systemLarge: .large
        case .systemMedium: .medium
        default: .small
        }
    }
}

// MARK: - Ornament

private struct QuranStrapOrnament: View {
    let pattern: Int
    let frame: QuranStrapFrame
    let colors: QuranWidgetColorSet
    let fullColor: Bool
    /// The name's cartouche, kept clear of the pattern.
    let cartouche: CGRect?

    var body: some View {
        ZStack {
            if fullColor {
                // An elliptical glow on the medallion's box: centre (.5, .55), r .6.
                Canvas { context, _ in
                    let toGlow = CGAffineTransform(translationX: frame.center.x, y: frame.center.y + 0.1 * frame.radiusY)
                        .scaledBy(x: 1, y: frame.radiusY / frame.radiusX)
                    var glow = context
                    glow.concatenate(toGlow)
                    glow.fill(
                        QuranStrapGeometry.medallion(frame, scale: 1).applying(toGlow.inverted()),
                        with: .radialGradient(
                            Gradient(colors: [colors.medallion, colors.medallionEnd]),
                            center: .zero,
                            startRadius: 0,
                            endRadius: 1.2 * frame.radiusX
                        )
                    )
                }
            }
            Canvas { context, size in
                let pattern = QuranStrapGeometry.patternPath(pattern: pattern, frame: frame, size: size)
                let outer = QuranStrapGeometry.medallion(frame, scale: QuranStrapGeometry.outerScale)
                let medallion = QuranStrapGeometry.medallion(frame, scale: 1)
                context.drawLayer { layer in
                    if fullColor {
                        layer.stroke(pattern, with: .color(colors.strapEdge), style: StrokeStyle(
                            lineWidth: frame.strap + 1.6, lineCap: .round, lineJoin: .round))
                        layer.stroke(pattern, with: .color(colors.strapFill), style: StrokeStyle(
                            lineWidth: frame.strap, lineCap: .round, lineJoin: .round))
                    } else {
                        layer.stroke(pattern, with: .color(.primary.opacity(0.45)), style: StrokeStyle(
                            lineWidth: 0.9, lineCap: .round))
                    }
                    // The medallion opens in the strapwork...
                    layer.blendMode = .clear
                    layer.fill(outer, with: .color(.black))
                    layer.blendMode = .normal
                    layer.stroke(outer, with: .color(fullColor ? colors.strapEdge : .primary.opacity(0.4)), lineWidth: 1)
                    layer.stroke(medallion, with: .color(fullColor ? colors.rim : .primary.opacity(0.8)), lineWidth: 1.3)
                    // ...and the cartouche sits clear of everything on the crown.
                    if let cartouche {
                        layer.blendMode = .clear
                        layer.fill(Path(roundedRect: cartouche, cornerRadius: cartouche.height / 2), with: .color(.black))
                    }
                }
            }
            .widgetAccentable()
        }
    }
}

private struct QuranStrapCartouche: View {
    let name: String
    let language: String
    let colors: QuranWidgetColorSet
    let fullColor: Bool

    static func isArabicScript(_ language: String) -> Bool { ["ar", "ur"].contains(language) }

    /// Capitals by the app language's rules: the Turkish "i" becomes "İ".
    static func label(_ name: String, _ language: String) -> String {
        isArabicScript(language) ? name : name.uppercased(with: Locale(identifier: language))
    }

    /// The cartouche's outer size (label, padding and both rings).
    static func size(name: String, language: String) -> CGSize {
        let arabicScript = isArabicScript(language)
        let font = arabicScript
            ? (WidgetTextFont(name: "Amiri-Bold", size: 12.5) ?? WidgetTextFont.systemFont(ofSize: 12.5))
            : WidgetTextFont.systemFont(ofSize: 9.5, weight: .bold)
        let text = label(name, language)
        let measured = (text as NSString).size(withAttributes: [.font: font, .kern: arabicScript ? 0 : 1.6])
        return CGSize(
            width: ceil(measured.width) + 24 + 6.8,
            height: ceil(measured.height) + (arabicScript ? 6 : 10) + 6.8
        )
    }

    var body: some View {
        let arabicScript = Self.isArabicScript(language)
        let label = Text(Self.label(name, language))
            .font(arabicScript ? .custom("Amiri-Bold", size: 12.5) : .system(size: 9.5, weight: .bold))
            .tracking(arabicScript ? 0 : 1.6)
            .foregroundStyle(fullColor ? colors.name : Color.primary)
            .lineLimit(1)
            .padding(.horizontal, 12)
            .padding(.vertical, arabicScript ? 3 : 5)
        let edge = fullColor ? colors.strapEdge : Color.primary.opacity(0.4)
        label
            .background(Capsule().stroke(edge, lineWidth: 1))
            .padding(3.4)
            .background(Capsule().fill(fullColor ? colors.cartouche : Color.clear))
            .overlay(Capsule().stroke(edge, lineWidth: 0.8))
            .widgetAccentable()
            .environment(\.layoutDirection, arabicScript ? .rightToLeft : .leftToRight)
    }
}

/// Quran's 12-lobed ayah rosette with the ayah number, always in
/// Arabic-Indic digits (it is part of the Quran text). Drawn once into a
/// template image so it can sit inline at the end of the ayah.
struct QuranRosetteMark: View {
    let number: Int
    let size: CGFloat

    var body: some View {
        ZStack {
            Canvas { context, canvasSize in
                let c = CGPoint(x: canvasSize.width / 2, y: canvasSize.height / 2)
                let r = canvasSize.width / 2 - 0.6, inner = r * 0.80, lobe = (r - inner) * 1.25
                var path = Path()
                for k in 0 ..< 12 {
                    let a0 = (Double(k) - 0.5) * 2 * .pi / 12, a1 = (Double(k) + 0.5) * 2 * .pi / 12
                    let p0 = CGPoint(x: c.x + inner * cos(a0), y: c.y + inner * sin(a0))
                    let p1 = CGPoint(x: c.x + inner * cos(a1), y: c.y + inner * sin(a1))
                    if k == 0 { path.move(to: p0) } else { path.addLine(to: p0) }
                    // The lobe: the arc of radius `lobe` from p0 to p1, bulging outward.
                    let chord = hypot(p1.x - p0.x, p1.y - p0.y) / 2
                    let mid = CGPoint(x: (p0.x + p1.x) / 2, y: (p0.y + p1.y) / 2)
                    let back = sqrt(max(0, lobe * lobe - chord * chord))
                    let outward = CGPoint(x: (mid.x - c.x), y: (mid.y - c.y))
                    let len = max(0.0001, hypot(outward.x, outward.y))
                    let centre = CGPoint(x: mid.x - outward.x / len * back, y: mid.y - outward.y / len * back)
                    let s = atan2(p0.y - centre.y, p0.x - centre.x)
                    let e = atan2(p1.y - centre.y, p1.x - centre.x)
                    path.addArc(center: centre, radius: lobe, startAngle: .radians(s), endAngle: .radians(e), clockwise: false)
                }
                path.closeSubpath()
                context.stroke(path, with: .color(.black), lineWidth: 0.8)
                context.stroke(
                    Path(ellipseIn: CGRect(x: c.x - inner * 0.8, y: c.y - inner * 0.8, width: inner * 1.6, height: inner * 1.6)),
                    with: .color(.black.opacity(0.5)),
                    lineWidth: 0.6
                )
            }
            Text(Self.arabicDigits(number))
                .font(.custom("Amiri-Bold", size: max(7, size * 0.44)))
                .foregroundColor(.black)
                .padding(.top, size * 0.12)
        }
        .frame(width: size, height: size)
    }

    static func arabicDigits(_ value: Int) -> String {
        String(String(value).map { ch in
            guard let d = ch.wholeNumberValue else { return ch }
            return Character(UnicodeScalar(0x0660 + d)!)
        })
    }

    /// An object-replacement character that CoreText lays out at `width`.
    static func placeholder(width: CGFloat, font: WidgetTextFont) -> NSAttributedString {
        let extent = UnsafeMutablePointer<CGFloat>.allocate(capacity: 1)
        extent.initialize(to: width)
        var callbacks = CTRunDelegateCallbacks(
            version: kCTRunDelegateVersion1,
            dealloc: { $0.assumingMemoryBound(to: CGFloat.self).deallocate() },
            getAscent: { _ in 0 },
            getDescent: { _ in 0 },
            getWidth: { $0.assumingMemoryBound(to: CGFloat.self).pointee }
        )
        guard let delegate = CTRunDelegateCreate(&callbacks, extent) else {
            extent.deallocate()
            return NSAttributedString(string: "")
        }
        return NSAttributedString(string: "\u{FFFC}", attributes: [
            .font: font,
            NSAttributedString.Key(kCTRunDelegateAttributeName as String): delegate,
        ])
    }

    @MainActor
    static func image(number: Int, size: CGFloat) -> Image? {
        let renderer = ImageRenderer(content: QuranRosetteMark(number: number, size: size))
        renderer.scale = 3
        #if os(macOS)
        guard let image = renderer.nsImage else { return nil }
        return Image(nsImage: image).renderingMode(.template)
        #else
        guard let image = renderer.uiImage else { return nil }
        return Image(uiImage: image).renderingMode(.template)
        #endif
    }
}

// MARK: - Fitting

/// Fits the ayah inside the medallion without ever cutting it: the
/// translation shrinks first, then the ayah, then the translation drops.
private struct QuranStrapTextLayout {
    let ayahSize: CGFloat
    let ayahFontName: String
    let ayahLineSpacing: CGFloat
    let rosetteSize: CGFloat
    let translation: String?
    let translationSize: CGFloat
    let translationLineSpacing: CGFloat
    let gap: CGFloat

    static func fit(snapshot: QuranWidgetSnapshot, frame: QuranStrapFrame, family: QuranStrapFamily) -> QuranStrapTextLayout {
        let fontName = snapshot.ayahBold ? "Amiri-Bold" : "Amiri-Regular"
        let ayahBase: CGFloat = family == .large ? 30 : family == .medium ? 24 : 20
        let translationBase: CGFloat = family == .large ? 13.5 : family == .medium ? 12 : 10.5
        let ayahMin: CGFloat = family == .small ? 15 : 17
        let translationMin: CGFloat = family == .small ? 9.5 : 10
        let gap: CGFloat = family == .large ? 10 : 4
        var ayahSize = ayahBase * snapshot.ayahTextScale
        var translationSize = translationBase * snapshot.translationTextScale
        var translation = snapshot.translation?.isEmpty == false ? snapshot.translation : nil
        // A little narrower than the box: SwiftUI wraps Amiri slightly
        // earlier than CoreText measures it.
        let width = max(1, frame.text.width * 0.93)

        func ayahHeight() -> CGFloat {
            let font = WidgetTextFont(name: fontName, size: ayahSize) ?? WidgetTextFont.systemFont(ofSize: ayahSize)
            let style = NSMutableParagraphStyle()
            style.lineSpacing = ayahSize * 0.12
            style.alignment = .center
            style.baseWritingDirection = .rightToLeft
            let text = NSMutableAttributedString(
                string: snapshot.verse.arabic + "\u{00A0}",
                attributes: [.font: font, .paragraphStyle: style]
            )
            // The rosette's room at the end of the line, as a run of its
            // exact width (whitespace would hang past the edge unmeasured).
            text.append(QuranRosetteMark.placeholder(width: ayahSize * 1.12 + 2, font: font))
            return blockHeight(text, font: font, spacing: ayahSize * 0.12)
        }
        // SwiftUI sets each line at the font's full line height plus the
        // spacing; count lines without spacing, then add it back.
        func blockHeight(_ text: NSAttributedString, font: WidgetTextFont, spacing: CGFloat) -> CGFloat {
            // Count lines the way CoreText wraps them, then set each at the
            // font's full line height plus the spacing, as SwiftUI does.
            let setter = CTFramesetterCreateWithAttributedString(text as CFAttributedString)
            let path = CGPath(rect: CGRect(x: 0, y: 0, width: width, height: 100_000), transform: nil)
            let frame = CTFramesetterCreateFrame(setter, CFRange(location: 0, length: 0), path, nil)
            let count = max(1, CFArrayGetCount(CTFrameGetLines(frame)))
            let lineHeight = ceil(font.ascender - font.descender + font.leading)
            return CGFloat(count) * lineHeight + CGFloat(count - 1) * spacing
        }
        func translationHeight() -> CGFloat {
            guard let translation else { return 0 }
            let font = WidgetTextFont.systemFont(
                ofSize: translationSize,
                weight: snapshot.translationBold ? .bold : .regular
            )
            return gap + blockHeight(
                NSAttributedString(string: translation, attributes: [.font: font]),
                font: font,
                spacing: translationSize * 0.2
            )
        }

        for _ in 0 ..< 200 {
            if ayahHeight() + translationHeight() <= frame.text.height { break }
            if translation != nil, translationSize > translationMin {
                translationSize = max(translationMin, translationSize - 0.5)
            } else if ayahSize > ayahMin {
                ayahSize = max(ayahMin, ayahSize - 0.5)
            } else if translation != nil {
                translation = nil
            } else if ayahSize > 11 {
                // Never cut the ayah: keep shrinking past the usual floor.
                ayahSize -= 0.5
            } else {
                break
            }
        }
        return QuranStrapTextLayout(
            ayahSize: ayahSize,
            ayahFontName: fontName,
            ayahLineSpacing: ayahSize * 0.12,
            rosetteSize: ayahSize * 1.12,
            translation: translation,
            translationSize: translationSize,
            translationLineSpacing: translationSize * 0.2,
            gap: gap
        )
    }
}

// MARK: - Geometry (mirrors quran_widget_style.dart)

enum QuranStrapFamily { case small, medium, large }

struct QuranStrapFrame {
    let center: CGPoint
    let radiusX: CGFloat
    let radiusY: CGFloat
    let unit: CGFloat
    let strap: CGFloat
    let text: CGRect
    let boundsHeight: CGFloat

    var crown: CGPoint { CGPoint(x: center.x, y: center.y - radiusY) }
}

enum QuranStrapGeometry {
    static let lobes: CGFloat = 12
    static let lobeDepth: CGFloat = 0.05
    static let outerScale: CGFloat = 1.035

    static func frame(size: CGSize, family: QuranStrapFamily) -> QuranStrapFrame {
        let w = size.width, h = size.height
        let small = family == .small, large = family == .large
        let cx = w / 2, cy = h / 2 + (small ? 5 : 6)
        let rx = w * (small || large ? 0.47 : 0.465)
        let ry = (h / 2) * (large ? 0.86 : small ? 0.82 : 0.80)
        let unit: CGFloat = small ? 15 : 19
        let inset = max(16, w / 2 - rx * (small ? 0.80 : 0.76))
        let top = cy - ry * 0.76 + 9, bottom = cy + ry * (large ? 0.62 : 0.70)
        return QuranStrapFrame(
            center: CGPoint(x: cx, y: cy),
            radiusX: rx,
            radiusY: ry,
            unit: unit,
            strap: unit * 0.26,
            text: CGRect(x: inset, y: top, width: max(1, w - inset * 2), height: max(1, bottom - top)),
            boundsHeight: h
        )
    }

    static func medallion(_ f: QuranStrapFrame, scale k: CGFloat) -> Path {
        var path = Path()
        for i in 0 ..< 240 {
            let a = CGFloat(i) / 240 * 2 * .pi
            let r = k * (1 + lobeDepth * (abs(cos(lobes / 2 * a)) - 1))
            let p = CGPoint(x: f.center.x + f.radiusX * r * cos(a), y: f.center.y + f.radiusY * r * sin(a))
            if i == 0 { path.move(to: p) } else { path.addLine(to: p) }
        }
        path.closeSubpath()
        return path
    }

    /// Thirteen patterns by Hankin's polygons-in-contact on Archimedean
    /// tilings, in `QuranWidgetPattern`'s order; `QuranPatternCycle` picks one
    /// per ayah.
    private static let patterns: [(tiling: String, contact: CGFloat, scale: CGFloat)] = [
        ("6.6.6", 60, 1.0), ("4.6.12", 52, 2.2), ("3.6.3.6", 60, 1.3), ("3.12.12", 66, 1.9), ("3.4.6.4", 58, 1.5),
        ("4.4.4.4", 67.5, 1.3), ("3.3.3.3.3.3", 70, 1.6), ("3.3.4.3.4", 50, 2.2), ("3.3.4.3.4", 72, 2.2),
        ("4.6.12", 70, 2.2), ("3.12.12", 75, 1.9), ("4.6.12", 45, 2.2), ("3.4.6.4", 50, 2.2),
    ]

    static func patternPath(pattern index: Int, frame: QuranStrapFrame, size: CGSize) -> Path {
        let pattern = patterns[min(max(index, 0), patterns.count - 1)]
        let origin = CGPoint(x: size.width / 2, y: size.height / 2)
        let l = frame.unit * pattern.scale
        let halfW = max(origin.x, size.width - origin.x) + 4
        let halfH = max(origin.y, size.height - origin.y) + 4
        let th = pattern.contact * .pi / 180
        var path = Path()
        tile(pattern.tiling, l: l, halfW: halfW, halfH: halfH) { polygon in
            for (a0, b0) in hankin(polygon, th) {
                let a = CGPoint(x: a0.x + origin.x, y: a0.y + origin.y)
                let b = CGPoint(x: b0.x + origin.x, y: b0.y + origin.y)
                if (a.x < -4 && b.x < -4) || (a.y < -4 && b.y < -4)
                    || (a.x > size.width + 4 && b.x > size.width + 4)
                    || (a.y > size.height + 4 && b.y > size.height + 4) { continue }
                path.move(to: a)
                path.addLine(to: b)
            }
        }
        return path
    }

    private static let s3: CGFloat = sqrt(3)

    private static func regular(_ c: CGPoint, _ r: CGFloat, _ n: Int, _ a0: CGFloat) -> [CGPoint] {
        (0 ..< n).map { k in
            let a = a0 + CGFloat(k) * 2 * .pi / CGFloat(n)
            return CGPoint(x: c.x + r * cos(a), y: c.y + r * sin(a))
        }
    }

    private static func towards(_ c: CGPoint, _ r: CGFloat, _ points: [CGPoint]) -> [CGPoint] {
        points.map { p -> CGPoint in
            let d = hypot(p.x - c.x, p.y - c.y)
            return CGPoint(x: c.x + (p.x - c.x) / d * r, y: c.y + (p.y - c.y) / d * r)
        }.sorted { atan2($0.y - c.y, $0.x - c.x) < atan2($1.y - c.y, $1.x - c.x) }
    }

    private static func mid(_ a: CGPoint, _ b: CGPoint) -> CGPoint { CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2) }
    private static func plus(_ a: CGPoint, _ b: CGPoint) -> CGPoint { CGPoint(x: a.x + b.x, y: a.y + b.y) }
    private static func minus(_ a: CGPoint, _ b: CGPoint) -> CGPoint { CGPoint(x: a.x - b.x, y: a.y - b.y) }

    private static func square(l: CGFloat, halfW: CGFloat, halfH: CGFloat, _ f: (CGPoint) -> Void) {
        let n = Int(ceil(max(halfW, halfH) / l)) + 3
        for j in -n ... n {
            for i in -n ... n {
                let p = CGPoint(x: CGFloat(i) * l, y: CGFloat(j) * l)
                if abs(p.x) > halfW + 3 * l || abs(p.y) > halfH + 3 * l { continue }
                f(p)
            }
        }
    }

    /// The squares, then the equilateral triangles between them: on each
    /// square edge, the outward triangle whose apex is another square's
    /// corner. All wound the same way, so every ray turns inward.
    private static func withTriangles(_ squares: [[CGPoint]], s: CGFloat, _ f: ([CGPoint]) -> Void) {
        func key(_ p: CGPoint) -> String { "\(Int((p.x * 20).rounded())),\(Int((p.y * 20).rounded()))" }
        let corners = Set(squares.flatMap { $0.map(key) })
        var seen = Set<String>()
        for q in squares {
            f(q)
            let c = CGPoint(x: (q[0].x + q[1].x + q[2].x + q[3].x) / 4, y: (q[0].y + q[1].y + q[2].y + q[3].y) / 4)
            for i in 0 ..< 4 {
                let a = q[i], b = q[(i + 1) % 4], m = mid(a, b)
                let out = minus(m, c), len = hypot(out.x, out.y)
                let apex = CGPoint(x: m.x + out.x / len * s * s3 / 2, y: m.y + out.y / len * s * s3 / 2)
                guard corners.contains(key(apex)) else { continue }
                let centroid = CGPoint(x: (a.x + b.x + apex.x) / 3, y: (a.y + b.y + apex.y) / 3)
                guard seen.insert(key(centroid)).inserted else { continue }
                f([b, a, apex])
            }
        }
    }

    private static func tile(_ tiling: String, l: CGFloat, halfW: CGFloat, halfH: CGFloat, _ f: ([CGPoint]) -> Void) {
        if tiling == "4.4.4.4" {
            square(l: l, halfW: halfW, halfH: halfH) { p in f(regular(p, l / sqrt(2), 4, .pi / 4)) }
            return
        }
        if tiling == "3.3.4.3.4" {
            // Snub square: squares turned ±15° alternately, triangles between.
            let s = l / ((sqrt(6) + sqrt(2)) / 2)
            var squares: [[CGPoint]] = []
            square(l: l, halfW: halfW, halfH: halfH) { p in
                squares.append(regular(p, s / sqrt(2), 4, .pi / 3))
                squares.append(regular(CGPoint(x: p.x + l / 2, y: p.y + l / 2), s / sqrt(2), 4, .pi / 6))
            }
            withTriangles(squares, s: s, f)
            return
        }
        let a1 = CGPoint(x: l, y: 0), a2 = CGPoint(x: l / 2, y: l * s3 / 2)
        let jn = Int(ceil(halfH / (l * s3 / 2))) + 2
        let iN = Int(ceil(halfW / l)) + jn + 2
        let deg = CGFloat.pi / 180
        for j in -jn ... jn {
            for i in -iN ... iN {
                let p = CGPoint(x: a1.x * CGFloat(i) + a2.x * CGFloat(j), y: a1.y * CGFloat(i) + a2.y * CGFloat(j))
                if abs(p.x) > halfW + 2 * l || abs(p.y) > halfH + 2 * l { continue }
                let triangles = [[p, plus(p, a1), plus(p, a2)], [p, plus(p, a2), plus(p, minus(a2, a1))]]
                func centroid(_ t: [CGPoint]) -> CGPoint { CGPoint(x: (t[0].x + t[1].x + t[2].x) / 3, y: (t[0].y + t[1].y + t[2].y) / 3) }
                func edgeMids(_ t: [CGPoint]) -> [CGPoint] { [mid(t[0], t[1]), mid(t[1], t[2]), mid(t[2], t[0])] }
                switch tiling {
                case "3.3.3.3.3.3":
                    for t in triangles { f(t) }
                case "6.6.6":
                    f(regular(p, l / s3, 6, 30 * deg))
                case "3.6.3.6":
                    f(regular(p, l / 2, 6, 0))
                    for t in triangles { f(towards(centroid(t), l / (2 * s3), edgeMids(t))) }
                case "3.12.12":
                    f(regular(p, (l / 2) / cos(15 * deg), 12, 15 * deg))
                    let s = l / (2 + s3)
                    for t in triangles { f(towards(centroid(t), s / s3, edgeMids(t))) }
                case "4.6.12":
                    let s = l / (3 + s3)
                    f(regular(p, s / (2 * sin(15 * deg)), 12, 15 * deg))
                    for q in [a1, a2, minus(a2, a1)] {
                        f(regular(mid(p, plus(p, q)), s / sqrt(2), 4, atan2(q.y, q.x) + 45 * deg))
                    }
                    for t in triangles { f(regular(centroid(t), s, 6, 0)) }
                default: // 3.4.6.4
                    let s = l / (1 + s3)
                    f(regular(p, s, 6, 30 * deg))
                    for q in [a1, a2, minus(a2, a1)] {
                        f(regular(mid(p, plus(p, q)), s / sqrt(2), 4, atan2(q.y, q.x) + 45 * deg))
                    }
                    for t in triangles { f(towards(centroid(t), s / s3, t)) }
                }
            }
        }
    }

    private static func hankin(_ poly: [CGPoint], _ th: CGFloat) -> [(CGPoint, CGPoint)] {
        let n = poly.count
        var out: [(CGPoint, CGPoint)] = []
        func unit(_ v: CGPoint) -> CGPoint { let d = hypot(v.x, v.y); return CGPoint(x: v.x / d, y: v.y / d) }
        func rotate(_ v: CGPoint, _ a: CGFloat) -> CGPoint {
            CGPoint(x: v.x * cos(a) - v.y * sin(a), y: v.x * sin(a) + v.y * cos(a))
        }
        for i in 0 ..< n {
            let j = (i + 1) % n
            let e1 = minus(poly[(i + 1) % n], poly[i]), e2 = minus(poly[(j + 1) % n], poly[j])
            let m1 = mid(poly[i], poly[(i + 1) % n]), d1 = rotate(unit(e1), th)
            let m2 = mid(poly[j], poly[(j + 1) % n]), d2 = rotate(CGPoint(x: -unit(e2).x, y: -unit(e2).y), -th)
            let den = d1.x * d2.y - d1.y * d2.x
            if abs(den) < 1e-9 { continue }
            let w = minus(m2, m1)
            let t = (w.x * d2.y - w.y * d2.x) / den
            let p = CGPoint(x: m1.x + d1.x * t, y: m1.y + d1.y * t)
            out.append((m1, p))
            out.append((p, m2))
        }
        return out
    }
}

struct HudaWidget: Widget {
    let kind = "HudaWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: HudaWidgetProvider()) { entry in
            HudaWidgetEntryView(entry: entry)
                .quranWidgetContainerBackground {
                    QuranStrapBackground(snapshot: entry.snapshot)
                }
        }
        .configurationDisplayName("Quran Verse")
        .description("An ayah with an optional translation, refreshed every hour.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
        .contentMarginsDisabled()
        .containerBackgroundRemovable(false)
    }
}

private extension View {
    @ViewBuilder
    func quranWidgetContainerBackground(
        @ViewBuilder background: () -> some View
    ) -> some View {
        #if os(macOS)
        containerBackground(for: .widget, content: background)
        #else
        if #available(iOS 17.0, *) {
            containerBackground(for: .widget, content: background)
        } else {
            self.background(background())
        }
        #endif
    }
}
