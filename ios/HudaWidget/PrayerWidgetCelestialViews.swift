import SwiftUI
import WidgetKit

// The prayer widget's home-screen faces: "the garland" (owner pick,
// 2026-12-10). A wreath of soft five-petal roses and leaves around the
// countdown opens from buds into bloom as the prayer comes nearer; "The day"
// threads the five prayers on a vine, a rose at each.
//
// The geometry mirrors `prayer_widget_preview.dart` (Settings › Widgets) and
// `PrayerGarlandRenderer.kt`; keep the three in step. Sizes below are in the
// mockup's points (small 170, medium 364×170, large 364×382) and scale with
// the widget.

// MARK: - Colours

/// The garland's colours, computed by the app from the palette's Lantern
/// tokens (`PrayerWidgetColors` in Dart) for both appearances.
struct PrayerGarlandColors {
    var plate: Color
    var plateEnd: Color
    /// The painted plate's layers (see `PrayerPlate`).
    var plateTop: Color
    var plateBottom: Color
    var lantern: Color
    /// Opaque; its alpha is `roseLightAlpha`, raised as the prayer nears.
    var roseLight: Color
    var roseLightAlpha: Double
    var vignette: Color
    var rim: Color
    var ink: Color
    var body: Color
    var muted: Color
    var faint: Color
    var accent: Color
    var gilt: Color
    var glow: Color
    var glowHi: Color
    var petalIn: Color
    var petalOut: Color
    var leaf: Color

    init?(_ json: [String: String]) {
        func color(_ key: String) -> Color? { json[key].flatMap(Color.init(argbHex:)) }
        guard let plate = color("plate"), let plateEnd = color("plateEnd"), let rim = color("rim"),
              let ink = color("ink"), let body = color("body"), let muted = color("muted"),
              let faint = color("faint"), let accent = color("accent"), let glow = color("glow"),
              let petalIn = color("petalIn"), let petalOut = color("petalOut"), let leaf = color("leaf")
        else { return nil }
        self.plate = plate; self.plateEnd = plateEnd; self.rim = rim
        // Stored colours from before the painted plate keep the plain one.
        plateTop = color("plateTop") ?? plate
        plateBottom = color("plateBottom") ?? plateEnd
        lantern = color("lantern") ?? .clear
        vignette = color("vignette") ?? .clear
        if let raw = json["roseLight"], raw.count == 9, let a = Int(raw.dropFirst().prefix(2), radix: 16),
           let opaque = Color(argbHex: "#FF" + raw.dropFirst(3)) {
            roseLight = opaque; roseLightAlpha = Double(a) / 255
        } else {
            roseLight = .clear; roseLightAlpha = 0
        }
        self.ink = ink; self.body = body; self.muted = muted; self.faint = faint
        self.accent = accent; self.gilt = color("gilt") ?? accent
        self.glow = glow; self.glowHi = color("glowHi") ?? petalIn
        self.petalIn = petalIn; self.petalOut = petalOut; self.leaf = leaf
    }

    private init(white: Void) {
        plate = .clear; plateEnd = .clear; rim = .clear
        plateTop = .clear; plateBottom = .clear; lantern = .clear
        roseLight = .clear; roseLightAlpha = 0; vignette = .clear
        ink = .white; body = .white
        muted = .white.opacity(0.75); faint = .white.opacity(0.5)
        accent = .white; gilt = .white.opacity(0.9)
        glow = .white.opacity(0.55); glowHi = .white
        petalIn = .white; petalOut = .white.opacity(0.7); leaf = .white.opacity(0.8)
    }

    /// Tinted and clear home screens (and the Mac desktop behind windows):
    /// the system recolours everything, so the garland is drawn in white.
    static let tinted = PrayerGarlandColors(white: ())

    /// Teal, for before the app's first sync (the values the app computes).
    private static let fallbackLight = PrayerGarlandColors([
        "plate": "#FFECEDEC", "plateEnd": "#FFDAE3E1", "rim": "#2E806C1E", "ink": "#FF0E3936",
        "body": "#FF1A1C1B", "muted": "#E6464746", "faint": "#80464746", "accent": "#FF165A56",
        "gilt": "#FF806C1E", "glow": "#FFE4D495", "glowHi": "#FFFAF9F8", "petalIn": "#FFE4D495",
        "petalOut": "#FF165A56", "leaf": "#FF806C1E",
        "plateTop": "#FFF4F5F5", "plateBottom": "#FFC6D2D0", "lantern": "#38E4D495",
        "roseLight": "#33E4D495", "vignette": "#170E3936",
    ])!
    private static let fallbackDark = PrayerGarlandColors([
        "plate": "#FF071D1C", "plateEnd": "#FF092625", "rim": "#38DECB7C", "ink": "#FFF7F3EA",
        "body": "#FFF7F3EA", "muted": "#A8F7F3EA", "faint": "#66F7F3EA", "accent": "#FFDECB7C",
        "gilt": "#FFDECB7C", "glow": "#FFADB376", "glowHi": "#FFC7C99F", "petalIn": "#FFC7C99F",
        "petalOut": "#FFADB376", "leaf": "#FFE2D18D",
        "plateTop": "#FF213227", "plateBottom": "#FF071C1A", "lantern": "#29ADB376",
        "roseLight": "#29ADB376", "vignette": "#42000000",
    ])!

    /// Follows the app's appearance: its own light/dark choice, or the
    /// device's when the app follows the system.
    static func resolve(_ appearance: PrayerWidgetAppearance, scheme: ColorScheme) -> PrayerGarlandColors {
        let dark = switch appearance.mode {
        case "dark": true
        case "light": false
        default: scheme == .dark
        }
        return dark
            ? PrayerGarlandColors(appearance.dark) ?? fallbackDark
            : PrayerGarlandColors(appearance.light) ?? fallbackLight
    }
}

// MARK: - Drawing

/// The garland's drawing (numbers shared with Dart's `PrayerGarlandPaint`).
enum PrayerGarlandDraw {
    static let rosesSmall = 18
    static let rosesLarge = 28
    static let bigRose: CGFloat = 0.11
    static let smallRose: CGFloat = 0.075
    static let headRose: CGFloat = 0.16

    /// Radians of [fraction] round the wreath: from the top, clockwise, or
    /// anticlockwise in a right-to-left language.
    static func angle(_ fraction: Double, rtl: Bool) -> CGFloat {
        CGFloat((-90 + (rtl ? -1 : 1) * fraction * 360) * .pi / 180)
    }

    /// A soft pool of light.
    static func glow(_ ctx: GraphicsContext, _ c: CGPoint, _ r: CGFloat, _ color: Color, _ alpha: Double) {
        guard r > 0 else { return }
        let gradient = Gradient(stops: [
            .init(color: color.opacity(alpha), location: 0),
            .init(color: color.opacity(alpha * 0.38), location: 0.45),
            .init(color: color.opacity(0), location: 1),
        ])
        ctx.fill(
            Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)),
            with: .radialGradient(gradient, center: c, startRadius: 0, endRadius: r)
        )
    }

    /// A rose of light: five soft petals, brighter at the heart; [bloom]
    /// opens it from a bud (0) to a full flower (1).
    static func rose(
        _ ctx: GraphicsContext, _ c: CGPoint, _ r: CGFloat, _ colors: PrayerGarlandColors,
        alpha: Double = 0.85, bloom: CGFloat = 1, rotation: CGFloat = 0, glowAlpha: Double = 0
    ) {
        if glowAlpha > 0 { glow(ctx, c, r * 2.6, colors.glow, glowAlpha) }
        let offset = r * (0.26 + 0.28 * bloom)
        let rx = r * (0.28 + 0.20 * bloom), ry = r * (0.20 + 0.15 * bloom)
        let gradient = Gradient(colors: [colors.petalIn.opacity(alpha), colors.petalOut.opacity(alpha * 0.3)])
        for i in 0..<5 {
            let a = (rotation - 90 + CGFloat(i) * 72) * .pi / 180
            var petal = ctx
            petal.translateBy(x: c.x + offset * cos(a), y: c.y + offset * sin(a))
            petal.rotate(by: .radians(Double(a)))
            petal.scaleBy(x: rx, y: ry)
            petal.fill(
                Path(ellipseIn: CGRect(x: -1, y: -1, width: 2, height: 2)),
                with: .radialGradient(gradient, center: CGPoint(x: -0.4, y: 0), startRadius: 0, endRadius: 1.4)
            )
        }
        let heart = r * 0.16
        ctx.fill(
            Path(ellipseIn: CGRect(x: c.x - heart, y: c.y - heart, width: heart * 2, height: heart * 2)),
            with: .color(colors.petalIn.opacity(min(1, alpha + 0.1)))
        )
    }

    /// A leaf [length] long, turned [degrees] from upright.
    static func leaf(_ ctx: GraphicsContext, _ at: CGPoint, _ length: CGFloat, _ degrees: CGFloat, _ color: Color, _ alpha: Double) {
        let h = length / 2, b = length * 0.3
        var path = Path()
        path.move(to: CGPoint(x: 0, y: -h))
        path.addQuadCurve(to: CGPoint(x: 0, y: h), control: CGPoint(x: b, y: 0))
        path.addQuadCurve(to: CGPoint(x: 0, y: -h), control: CGPoint(x: -b, y: 0))
        path.closeSubpath()
        var c = ctx
        c.translateBy(x: at.x, y: at.y)
        c.rotate(by: .degrees(Double(degrees)))
        c.fill(path, with: .color(color.opacity(alpha)))
    }

    /// The wreath: roses and pairs of leaves round a hairline, open up to
    /// [progress], the newest glowing at the head.
    static func garland(
        _ ctx: GraphicsContext, center c: CGPoint, radius R: CGFloat, roses N: Int, progress n: Double,
        colors: PrayerGarlandColors, rtl: Bool, roseScale: CGFloat = 1
    ) {
        glow(ctx, c, R * 1.15, colors.glow, 0.14 + 0.3 * n)
        ctx.stroke(
            Path(ellipseIn: CGRect(x: c.x - R, y: c.y - R, width: R * 2, height: R * 2)),
            with: .color(colors.leaf.opacity(0.22)), lineWidth: 0.8
        )
        let dir: Double = rtl ? -1 : 1
        for i in 0..<N {
            let fraction = Double(i) / Double(N)
            let on = fraction <= n
            let deg = -90 + dir * (fraction + 0.5 / Double(N)) * 360
            let rad = CGFloat(deg * .pi / 180)
            for side: CGFloat in [-1, 1] {
                let rr = R + side * R * 0.05
                leaf(ctx, CGPoint(x: c.x + rr * cos(rad), y: c.y + rr * sin(rad)), R * 0.13,
                     CGFloat(deg) + side * 35, colors.leaf, on ? 0.5 : 0.2)
            }
        }
        for i in 0..<N {
            let fraction = Double(i) / Double(N)
            let on = fraction <= n
            let a = angle(fraction, rtl: rtl)
            rose(ctx, CGPoint(x: c.x + R * cos(a), y: c.y + R * sin(a)),
                 R * (i % 2 == 0 ? bigRose : smallRose) * roseScale, colors,
                 alpha: on ? 0.9 : 0.28, bloom: on ? 1 : 0.4, rotation: CGFloat(i) * 23)
        }
        let head = angle(n, rtl: rtl)
        rose(ctx, CGPoint(x: c.x + R * cos(head), y: c.y + R * sin(head)), R * headRose * roseScale, colors,
             alpha: 1, bloom: 1, rotation: 11, glowAlpha: 0.7)
    }

    enum RoseState { case passed, next, future }

    /// A prayer's rose on the vine.
    static func mark(_ ctx: GraphicsContext, _ c: CGPoint, _ r: CGFloat, _ state: RoseState, _ colors: PrayerGarlandColors) {
        let rotation = (c.x * 7 + c.y * 3).truncatingRemainder(dividingBy: 72)
        switch state {
        case .next: rose(ctx, c, r * 1.15, colors, alpha: 1, rotation: rotation, glowAlpha: 0.6)
        case .passed: rose(ctx, c, r * 0.95, colors, alpha: 0.5, rotation: rotation)
        case .future: rose(ctx, c, r * 0.95, colors, alpha: 0.32, bloom: 0.42, rotation: rotation)
        }
    }

    /// "The day": a soft stem through the roses, a pair of leaves between
    /// each, running across ([vertical] false) or down.
    static func vine(_ ctx: GraphicsContext, _ slots: [(CGPoint, RoseState)], radius r: CGFloat, vertical: Bool, colors: PrayerGarlandColors) {
        guard let first = slots.first?.0, let last = slots.last?.0, slots.count > 1 else { return }
        let forward: CGFloat = vertical ? 1 : (last.x > first.x ? 1 : -1)
        var path = Path()
        path.move(to: vertical ? CGPoint(x: first.x, y: first.y - r * 2) : CGPoint(x: first.x - forward * r * 2, y: first.y))
        path.addLine(to: first)
        for i in 1..<slots.count {
            let p0 = slots[i - 1].0, p1 = slots[i].0
            let mid = CGPoint(x: (p0.x + p1.x) / 2, y: (p0.y + p1.y) / 2)
            let sign: CGFloat = i % 2 == 1 ? 1 : -1
            let q = vertical ? CGPoint(x: mid.x + sign * r * 0.9, y: mid.y) : CGPoint(x: mid.x, y: mid.y + sign * r * 0.9)
            path.addQuadCurve(to: p1, control: q)
            let at = CGPoint(x: (mid.x + q.x) / 2, y: (mid.y + q.y) / 2)
            let degrees: CGFloat = vertical ? (sign > 0 ? 50 : -50) : (sign > 0 ? 140 : 40)
            let lit = slots[i - 1].1 == .passed ? 0.45 : 0.25
            let nudge = vertical ? CGPoint(x: sign * 2, y: 0) : CGPoint(x: 0, y: sign * 2)
            leaf(ctx, CGPoint(x: at.x + nudge.x, y: at.y + nudge.y), r * 1.1, degrees, colors.leaf, lit)
            leaf(ctx, CGPoint(x: at.x - nudge.x, y: at.y - nudge.y), r * 0.8, degrees + 70, colors.leaf, lit * 0.8)
        }
        path.addLine(to: vertical ? CGPoint(x: last.x, y: last.y + r * 2) : CGPoint(x: last.x + forward * r * 2, y: last.y))
        ctx.stroke(path, with: .color(colors.leaf.opacity(0.35)), lineWidth: 1)
        for (c, state) in slots { mark(ctx, c, r, state, colors) }
    }
}

// MARK: - The plate

/// The plate (owner pick "A + B", 2026-12-10), as Dart's `PrayerPlate`: a
/// deeper 170° fall, a lantern light from above, the next prayer's rose
/// throwing its light across the plate, and a faint vignette.
enum PrayerPlate {
    static func draw(_ ctx: GraphicsContext, size: CGSize, colors c: PrayerGarlandColors, light: CGPoint?, near: Double) {
        let w = size.width, h = size.height
        let rect = CGRect(origin: .zero, size: size)
        let dx: CGFloat = 0.17365, dy: CGFloat = 0.98481
        let half = (w * dx + h * dy) / 2
        let centre = CGPoint(x: w / 2, y: h / 2)
        ctx.fill(Path(rect), with: .linearGradient(
            Gradient(stops: [.init(color: c.plateTop, location: 0), .init(color: c.plate, location: 0.42),
                             .init(color: c.plateBottom, location: 1)]),
            startPoint: CGPoint(x: centre.x - dx * half, y: centre.y - dy * half),
            endPoint: CGPoint(x: centre.x + dx * half, y: centre.y + dy * half)))
        ellipse(ctx, rect, CGPoint(x: w * 0.5, y: -h * 0.08), w * 0.9, h * 0.55,
                Gradient(stops: [.init(color: c.lantern, location: 0), .init(color: c.lantern.opacity(0), location: 0.75)]))
        if c.roseLightAlpha > 0 {
            let a = min(1, c.roseLightAlpha + 0.13 * near)
            let r = max(w, h) * 1.05
            ellipse(ctx, rect, light ?? CGPoint(x: w * 0.2, y: 0), r, r, Gradient(stops: [
                .init(color: c.roseLight.opacity(a), location: 0),
                .init(color: c.roseLight.opacity(a * 0.45), location: 0.3),
                .init(color: c.roseLight.opacity(0), location: 0.7),
            ]))
        }
        ellipse(ctx, rect, CGPoint(x: w * 0.5, y: h * 0.45), w * 0.75, h * 0.8,
                Gradient(stops: [.init(color: c.vignette.opacity(0), location: 0.58), .init(color: c.vignette, location: 1)]))
    }

    /// A radial gradient stretched to an ellipse of radii [rx] × [ry], filling [rect].
    private static func ellipse(_ ctx: GraphicsContext, _ rect: CGRect, _ centre: CGPoint, _ rx: CGFloat, _ ry: CGFloat, _ gradient: Gradient) {
        guard rx > 0, ry > 0 else { return }
        let squash = ry / rx
        var c = ctx
        c.translateBy(x: centre.x, y: centre.y)
        c.scaleBy(x: 1, y: squash)
        let local = CGRect(x: rect.minX - centre.x, y: (rect.minY - centre.y) / squash,
                           width: rect.width, height: rect.height / squash)
        c.fill(Path(local), with: .radialGradient(gradient, center: .zero, startRadius: 0, endRadius: rx))
    }

    /// Where the plate's light comes from: the wreath's head, the next
    /// prayer's rose on the vine, or the lone rose with no location.
    static func light(_ f: PrayerFaceContext, family: WidgetFamily, size: CGSize) -> CGPoint? {
        let k = f.k
        if f.entry.isEmptyState { return PrayerEmptyRose(family: family, size: size, k: k, rtl: f.rtl).center }
        func head(_ c: CGPoint, _ r: CGFloat) -> CGPoint {
            let a = PrayerGarlandDraw.angle(f.entry.progress, rtl: f.rtl)
            return CGPoint(x: c.x + r * cos(a), y: c.y + r * sin(a))
        }
        if f.entry.settings.design == .hero {
            switch family {
            case .systemSmall: return head(CGPoint(x: size.width / 2, y: size.height / 2), 60 * k)
            case .systemLarge, .systemExtraLarge:
                return head(CGPoint(x: size.width / 2, y: 162 * k + (size.height - 382 * k) / 2), 102 * k)
            default: return head(CGPoint(x: f.rtl ? size.width - 86 * k : 86 * k, y: size.height / 2), 60 * k)
            }
        }
        guard let i = f.five.firstIndex(where: { f.state($0.0, $0.1) == .next }).map(CGFloat.init) else { return nil }
        switch family {
        case .systemSmall, .systemLarge, .systemExtraLarge:
            let large = family != .systemSmall
            let top = (large ? 92 : 32) * k, rowH = (large ? 40 : 26) * k, mx = (large ? 30 : 22) * k
            return CGPoint(x: f.rtl ? size.width - mx : mx, y: top + i * rowH + rowH / 2)
        default:
            let pad = 22 * k, step = (size.width - pad * 2) / 5, x = pad + (i + 0.5) * step
            return CGPoint(x: f.rtl ? size.width - x : x, y: 78 * k + (size.height - 170 * k) / 2)
        }
    }
}

// MARK: - Shared pieces

/// What a face needs: the entry, its colours and words, and the scale.
struct PrayerFaceContext {
    let entry: PrayerWidgetEntry
    let colors: PrayerGarlandColors
    let format: PrayerWidgetFormat
    /// Design points to the widget's points.
    let k: CGFloat
    /// The Content size setting, for text.
    let text: CGFloat
    let tinted: Bool

    var rtl: Bool { format.isRTL }

    /// The mockup's box for each size, in points.
    static func design(_ family: WidgetFamily) -> CGSize {
        switch family {
        case .systemSmall: CGSize(width: 170, height: 170)
        case .systemLarge, .systemExtraLarge: CGSize(width: 364, height: 382)
        default: CGSize(width: 364, height: 170)
        }
    }

    static func make(_ entry: PrayerWidgetEntry, family: WidgetFamily, size: CGSize, colors: PrayerGarlandColors, tinted: Bool) -> PrayerFaceContext {
        let design = design(family)
        return PrayerFaceContext(
            entry: entry,
            colors: colors,
            format: PrayerWidgetFormat(settings: entry.settings),
            k: min(size.width / design.width, size.height / design.height),
            text: CGFloat(min(140, max(60, entry.settings.contentSize))) / 100,
            tinted: tinted
        )
    }

    /// The saved location needs checking in the app.
    var verify: Bool { entry.settings.needsVerification }

    /// "Location to verify", with its hollow rose, in place of a line.
    func note(_ key: String = "verifyShort", size: CGFloat) -> some View {
        HStack(spacing: 4 * k) {
            PrayerHollowRose()
                .stroke(colors.gilt, lineWidth: 0.9 * k)
                .frame(width: size * 0.85 * k * text, height: size * 0.85 * k * text)
            Text(format.string(key)).font(font(size)).foregroundColor(colors.gilt)
                .lineLimit(1).minimumScaleFactor(0.7)
        }
        .widgetAccentable()
    }
    var latin: Bool { !["ar", "ur", "bn", "fa"].contains(format.language) }

    func font(_ size: CGFloat, bold: Bool = false) -> Font {
        .custom(bold ? "Amiri-Bold" : "Amiri-Regular", size: size * k * text)
    }

    var target: Prayer? { entry.displayedPrayer }
    var targetDate: Date? { entry.displayedPrayerDate }

    func name(_ prayer: Prayer, _ date: Date) -> String { format.prayerName(prayer, on: date) }

    var targetName: String {
        guard let target, let targetDate else { return "" }
        return name(target, targetDate)
    }

    /// "at 3:05 PM", or "until iqamah" while it counts to the iqamah.
    var sub: String {
        if entry.countdownMode == .elapsed { return format.string("untilIqamah") }
        guard let targetDate else { return "" }
        return format.string("atTime", time: format.time(targetDate))
    }

    var dayWords: [String: String] { format.day(entry.date) }

    /// The timetable's own day: after Isha it's tomorrow's prayers.
    var timetableWords: [String: String] { format.day(five.first?.1 ?? entry.date) }

    /// Where this prayer stands at this entry.
    func state(_ prayer: Prayer, _ date: Date) -> PrayerGarlandDraw.RoseState {
        if let targetDate, abs(date.timeIntervalSince(targetDate)) < 1, prayer == target { return .next }
        return date <= entry.date ? .passed : .future
    }

    func color(_ state: PrayerGarlandDraw.RoseState) -> Color {
        switch state {
        case .next: colors.accent
        case .passed: colors.faint
        case .future: colors.body
        }
    }

    /// The five prayers of the entry's day.
    var five: [(Prayer, Date)] { entry.dayPrayers.filter { $0.0 != .sunrise } }

    /// A date's eyebrow: small capitals in Latin scripts.
    func eyebrow(_ text: String) -> Text {
        Text(latin ? text.uppercased(with: Locale(identifier: format.language)) : text)
            .font(font(latin ? 10 : 12, bold: true))
            .tracking(latin ? 1.7 * k : 0)
            .foregroundColor(colors.gilt)
    }

    /// A time with its day period a little smaller and quieter.
    func time(_ date: Date, size: CGFloat, color: Color, bold: Bool = false) -> Text {
        let parts = format.clockParts(date)
        let clock = Text(parts.time).font(font(size, bold: bold)).foregroundColor(color)
        guard let period = parts.period else { return clock }
        let small = Text(period).font(font(size * 0.78, bold: bold)).foregroundColor(color.opacity(0.8))
        return format.periodFirst ? small + Text("\u{00A0}") + clock : clock + Text("\u{00A0}") + small
    }

    /// A time without its period: "3:05".
    func bare(_ date: Date) -> String { format.clockParts(date).time }
}

/// The live countdown: the system's timer ("1:11:20", "44:20"). A live
/// minute-only count doesn't exist: at minute precision the system writes
/// the units out ("1 hour, 11 minutes"), too long for the wreath.
struct PrayerCountdownText: View {
    let entry: PrayerWidgetEntry
    let format: PrayerWidgetFormat

    var body: some View {
        if let text = Self.text(entry) {
            text
                .environment(\.locale, format.timerLocale)
                .monospacedDigit()
        } else {
            Text(format.duration(0))
        }
    }

    /// For text runs: the same timer as a `Text`.
    static func text(_ entry: PrayerWidgetEntry) -> Text? {
        guard let target = entry.countdownTargetDate, target > entry.date else { return nil }
        return Text(timerInterval: entry.date...target, countsDown: true, showsHours: true)
    }
}

/// Name · dotted leaders · time.
struct PrayerLeaderRow<Trailing: View>: View {
    let name: Text
    let trailing: Trailing
    let color: Color

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            name.lineLimit(1).layoutPriority(1)
            Line()
                .stroke(color.opacity(0.35), style: StrokeStyle(lineWidth: 1, dash: [1, 2]))
                .frame(height: 1)
                .frame(minWidth: 8)
            trailing.lineLimit(1).layoutPriority(1)
        }
    }

    private struct Line: Shape {
        func path(in rect: CGRect) -> Path {
            var p = Path()
            p.move(to: CGPoint(x: rect.minX, y: rect.midY))
            p.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
            return p
        }
    }
}

// MARK: - The widget

struct PrayerCelestialWidgetView: View {
    let entry: PrayerWidgetEntry
    let family: WidgetFamily

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.widgetRenderingMode) private var renderingMode

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let face = context(size)
            ZStack {
                switch (family, entry.settings.design) {
                case (.systemSmall, .hero): PrayerNextSmall(f: face, size: size)
                case (.systemSmall, _): PrayerDaySmall(f: face, size: size)
                case (.systemLarge, .hero), (.systemExtraLarge, .hero): PrayerNextLarge(f: face, size: size)
                case (.systemLarge, _), (.systemExtraLarge, _): PrayerDayLarge(f: face, size: size)
                case (_, .hero): PrayerNextMedium(f: face, size: size)
                default: PrayerDayMedium(f: face, size: size)
                }
            }
            .environment(\.layoutDirection, face.rtl ? .rightToLeft : .leftToRight)
        }
    }

    private func context(_ size: CGSize) -> PrayerFaceContext {
        let tinted = renderingMode != .fullColor
        return PrayerFaceContext.make(
            entry, family: family, size: size,
            colors: tinted ? .tinted : PrayerGarlandColors.resolve(entry.settings.appearance, scheme: colorScheme),
            tinted: tinted
        )
    }
}

/// The name and countdown in the wreath's heart.
private struct PrayerHeart: View {
    let f: PrayerFaceContext
    let name: CGFloat
    let count: CGFloat
    let sub: CGFloat
    /// The line under the countdown becomes "Location to verify" when the
    /// location needs checking (not on large, which has the voice line).
    var noteInSub = true

    var body: some View {
        VStack(spacing: 0) {
            Text(f.targetName)
                .font(f.font(name, bold: true))
                .foregroundColor(f.colors.accent)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            PrayerCountdownText(entry: f.entry, format: f.format)
                .font(f.font(count))
                .foregroundColor(f.colors.ink)
                .shadow(color: f.colors.glow.opacity(f.tinted ? 0 : 0.5), radius: count * 0.22 * f.k)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .widgetAccentable()
            if sub > 0 && f.verify && noteInSub {
                f.note(size: sub * 0.92).padding(.top, 3 * f.k)
            } else if sub > 0 {
                Text(f.sub)
                    .font(f.font(sub))
                    .foregroundColor(f.colors.muted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .padding(.top, 3 * f.k)
            }
        }
        .multilineTextAlignment(.center)
    }
}

private struct PrayerGarlandLayer: View {
    let f: PrayerFaceContext
    let center: CGPoint
    let radius: CGFloat
    let roses: Int

    var body: some View {
        Canvas { ctx, _ in
            PrayerGarlandDraw.garland(ctx, center: center, radius: radius, roses: roses,
                                      progress: f.entry.progress, colors: f.colors, rtl: f.rtl)
        }
        // Canvas doesn't mirror itself; the centre is already placed.
        .environment(\.layoutDirection, .leftToRight)
        .widgetAccentable()
    }
}

struct PrayerNextSmall: View {
    let f: PrayerFaceContext
    let size: CGSize

    var body: some View {
        let k = f.k
        ZStack {
            PrayerGarlandLayer(f: f, center: CGPoint(x: size.width / 2, y: size.height / 2),
                               radius: 60 * k, roses: PrayerGarlandDraw.rosesSmall)
            PrayerHeart(f: f, name: 12.5, count: 30, sub: 10.5)
                .frame(width: 104 * k)
        }
    }
}

struct PrayerNextMedium: View {
    let f: PrayerFaceContext
    let size: CGSize

    /// The coming prayer and the two after it; earlier ones fill in when
    /// it's late in the day, so there are always three rows.
    private var rows: [(Prayer, Date)] {
        let five = f.five
        guard let index = five.firstIndex(where: { f.state($0.0, $0.1) == .next }) else {
            var rows: [(Prayer, Date)] = []
            if let p = f.entry.upcomingPrayer, let d = f.entry.upcomingPrayerDate { rows.append((p, d)) }
            if let p = f.entry.followingPrayer, let d = f.entry.followingPrayerDate { rows.append((p, d)) }
            return rows
        }
        let start = max(0, min(index, five.count - 3))
        return Array(five[start..<min(five.count, start + 3)])
    }

    var body: some View {
        let k = f.k
        let cx: CGFloat = f.rtl ? size.width - 86 * k : 86 * k
        ZStack(alignment: .topLeading) {
            PrayerGarlandLayer(f: f, center: CGPoint(x: cx, y: size.height / 2),
                               radius: 60 * k, roses: PrayerGarlandDraw.rosesSmall)
            // The heart: centred in the wreath, on the leading side.
            HStack(spacing: 0) {
                PrayerHeart(f: f, name: 13, count: 32, sub: 0)
                    .frame(width: 104 * k)
                    .frame(width: 172 * k)
                Spacer(minLength: 0)
            }
            .frame(width: size.width, height: size.height)
            HStack(spacing: 0) {
                Spacer(minLength: 180 * k)
                VStack(alignment: .leading, spacing: 6 * k) {
                    ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                        let state = f.state(row.0, row.1)
                        let color = f.color(state)
                        PrayerLeaderRow(
                            name: Text(f.name(row.0, row.1)).font(f.font(13, bold: state == .next)).foregroundColor(color),
                            trailing: f.time(row.1, size: 13, color: color, bold: state == .next),
                            color: color
                        )
                    }
                    Group {
                        if f.verify {
                            f.note(size: 11.5)
                        } else {
                            Text(f.sub)
                                .font(f.font(11.5))
                                .foregroundColor(f.colors.muted)
                                .lineLimit(1)
                        }
                    }
                    .padding(.top, 4 * k)
                }
                .frame(maxHeight: .infinity)
                Spacer(minLength: 22 * k).frame(maxWidth: 22 * k)
            }
            .frame(width: size.width, height: size.height)
        }
    }
}

struct PrayerNextLarge: View {
    let f: PrayerFaceContext
    let size: CGSize

    var body: some View {
        let k = f.k
        let day = f.dayWords
        let line = f.entry.lineKey.map { (f.format.string("line.\($0)"), f.format.string("source.\($0)")) }
        ZStack(alignment: .top) {
            PrayerGarlandLayer(f: f, center: CGPoint(x: size.width / 2, y: 162 * k + (size.height - 382 * k) / 2),
                               radius: 102 * k, roses: PrayerGarlandDraw.rosesLarge)
            PrayerHeart(f: f, name: 17, count: 56, sub: 13.5, noteInSub: false)
                .frame(width: 170 * k)
                .position(x: size.width / 2, y: 162 * k + (size.height - 382 * k) / 2)
            VStack(spacing: 0) {
                f.eyebrow([day["weekday"], day["hijri"]].compactMap { $0 }.joined(separator: " · "))
                    .lineLimit(1)
                    .padding(.top, 16 * k)
                Spacer()
                if f.verify {
                    f.note("verify", size: 13)
                } else if let line, !line.0.hasPrefix("line.") {
                    Text(line.0)
                        .font(f.font(13).italic())
                        .foregroundColor(f.colors.gilt)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                    Text(line.1)
                        .font(f.font(10))
                        .foregroundColor(f.colors.muted)
                        .lineLimit(1)
                        .padding(.top, 2 * k)
                }
            }
            .padding(.horizontal, 24 * k)
            .padding(.bottom, 16 * k)
            .frame(width: size.width, height: size.height)
        }
    }
}

struct PrayerDaySmall: View {
    let f: PrayerFaceContext
    let size: CGSize

    var body: some View { PrayerDayColumn(f: f, size: size, large: false) }
}

struct PrayerDayLarge: View {
    let f: PrayerFaceContext
    let size: CGSize

    var body: some View { PrayerDayColumn(f: f, size: size, large: true) }
}

/// "The day", small and large: the five prayers down a vine.
private struct PrayerDayColumn: View {
    let f: PrayerFaceContext
    let size: CGSize
    let large: Bool

    var body: some View {
        let k = f.k
        let top = (large ? 92 : 32) * k, rowH = (large ? 40 : 26) * k
        let fs: CGFloat = large ? 16 : 12.5, mx = (large ? 30 : 22) * k
        let five = f.five
        let x = f.rtl ? size.width - mx : mx
        let slots = five.enumerated().map { i, p in
            (CGPoint(x: x, y: top + CGFloat(i) * rowH + rowH / 2), f.state(p.0, p.1))
        }
        let day = f.timetableWords
        ZStack(alignment: .topLeading) {
            Canvas { ctx, _ in
                PrayerGarlandDraw.vine(ctx, slots, radius: rowH * (large ? 0.34 : 0.36), vertical: true, colors: f.colors)
            }
            .environment(\.layoutDirection, .leftToRight)
            .widgetAccentable()
            ForEach(Array(five.enumerated()), id: \.offset) { i, p in
                let state = slots[i].1
                let color = f.color(state)
                PrayerLeaderRow(
                    name: Text(f.name(p.0, p.1)).font(f.font(fs, bold: state == .next)).foregroundColor(color),
                    trailing: trailing(p.1, state: state, size: fs, color: color),
                    color: color
                )
                .frame(height: rowH)
                .padding(.leading, mx * 2 - 2 * k)
                .padding(.trailing, 16 * k)
                .offset(y: top + CGFloat(i) * rowH)
            }
            if large {
                VStack(alignment: .leading, spacing: 3 * k) {
                    f.eyebrow(day["weekday"] ?? "")
                    HStack(alignment: .firstTextBaseline, spacing: 10 * k) {
                        Text(day["date"] ?? "").font(f.font(22)).foregroundColor(f.colors.ink)
                        Text(day["hijri"] ?? "").font(f.font(12.5)).foregroundColor(f.colors.muted)
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                }
                .padding(.horizontal, 22 * k)
                .padding(.top, 18 * k)
                if f.verify {
                    f.note("verify", size: 12)
                        .padding(.horizontal, 22 * k)
                        .padding(.top, 74 * k)
                }
                VStack(spacing: 2 * k) {
                    Spacer()
                    if let sunrise = f.entry.dayPrayers.first(where: { $0.0 == .sunrise })?.1 {
                        night(f.format.prayerName(.sunrise, on: sunrise), sunrise, italic: true)
                    }
                    if let middle = f.entry.middleOfNight { night(f.format.string("middleOfNight"), middle) }
                    if let last = f.entry.lastThirdOfNight { night(f.format.string("lastThird"), last) }
                }
                .padding(.horizontal, 22 * k)
                .padding(.bottom, 16 * k)
                .frame(width: size.width, height: size.height)
            } else if f.verify {
                f.note(size: 10.5)
                    .padding(.horizontal, 15 * k)
                    .padding(.top, 11 * k)
            } else {
                f.eyebrow([day["weekday"], day["dateShort"]].compactMap { $0 }.joined(separator: " · "))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .padding(.horizontal, 15 * k)
                    .padding(.top, 12 * k)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
    }

    private func trailing(_ date: Date, state: PrayerGarlandDraw.RoseState, size: CGFloat, color: Color) -> Text {
        let time = f.time(date, size: size, color: color, bold: state == .next)
        guard large, state == .next, let timer = PrayerCountdownText.text(f.entry) else { return time }
        return timer.font(f.font(size)).foregroundColor(f.colors.ink)
            + Text("  ·  ").font(f.font(size)).foregroundColor(color.opacity(0.4))
            + time
    }

    private func night(_ name: String, _ date: Date, italic: Bool = false) -> some View {
        let color = italic ? f.colors.muted : f.colors.body
        return PrayerLeaderRow(
            name: Text(name).font(italic ? f.font(12).italic() : f.font(12)).foregroundColor(color),
            trailing: f.time(date, size: 12, color: color),
            color: color
        )
    }
}

/// "The day", medium: five roses across on a vine, the names and times
/// beneath.
struct PrayerDayMedium: View {
    let f: PrayerFaceContext
    let size: CGSize

    var body: some View {
        let k = f.k
        let pad = 22 * k, cy = 78 * k + (size.height - 170 * k) / 2, r = 17 * k
        let five = f.five
        let step = (size.width - pad * 2) / 5
        let slots = five.enumerated().map { i, p -> (CGPoint, PrayerGarlandDraw.RoseState) in
            let x = pad + (CGFloat(i) + 0.5) * step
            return (CGPoint(x: f.rtl ? size.width - x : x, y: cy), f.state(p.0, p.1))
        }
        let day = f.timetableWords
        ZStack(alignment: .topLeading) {
            Canvas { ctx, _ in
                PrayerGarlandDraw.vine(ctx, slots, radius: r, vertical: false, colors: f.colors)
            }
            .environment(\.layoutDirection, .leftToRight)
            .widgetAccentable()
            HStack(alignment: .firstTextBaseline) {
                (f.eyebrow(day["weekday"] ?? "") + Text("  ") + Text(day["date"] ?? "").font(f.font(13)).foregroundColor(f.colors.ink))
                    .lineLimit(1)
                Spacer(minLength: 8 * k)
                inText.font(f.font(12.5)).foregroundColor(f.colors.muted).lineLimit(1)
            }
            .padding(.horizontal, 22 * k)
            .padding(.top, 14 * k)
            .frame(width: size.width, alignment: .topLeading)
            .environment(\.layoutDirection, f.rtl ? .rightToLeft : .leftToRight)
            ForEach(Array(five.enumerated()), id: \.offset) { i, p in
                let state = slots[i].1
                let color = f.color(state)
                VStack(spacing: 0) {
                    Text(f.name(p.0, p.1)).font(f.font(13, bold: state == .next))
                    Text(f.bare(p.1)).font(f.font(12.5, bold: state == .next))
                }
                .foregroundColor(color)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(width: step)
                .position(x: slots[i].0.x, y: cy + r + 5 * k + 15 * k * f.text)
            }
            if f.verify {
                f.note("verify", size: 11)
                    .environment(\.layoutDirection, f.rtl ? .rightToLeft : .leftToRight)
                    .frame(width: size.width, height: size.height - 10 * k, alignment: .bottom)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        // Positions are already mirrored for right-to-left.
        .environment(\.layoutDirection, .leftToRight)
    }

    /// "Asr in 1:11" with the live timer in place of {time}.
    private var inText: Text {
        let template = f.format.string("prayerInTime", prayer: f.targetName)
        guard let timer = PrayerCountdownText.text(f.entry),
              let range = template.range(of: "{time}") else { return Text(template) }
        return Text(String(template[..<range.lowerBound])) + timer + Text(String(template[range.upperBound...]))
    }
}

/// A hollow five-petal rose: the mark for "something to check".
struct PrayerHollowRose: Shape {
    func path(in rect: CGRect) -> Path {
        let r = min(rect.width, rect.height) / 2 * 0.92
        let c = CGPoint(x: rect.midX, y: rect.midY)
        var path = Path()
        for i in 0..<5 {
            let a = (-90 + CGFloat(i) * 72) * .pi / 180
            let petal = Path(ellipseIn: CGRect(x: -r * 0.42, y: -r * 0.3, width: r * 0.84, height: r * 0.6))
            path.addPath(petal, transform: CGAffineTransform(translationX: c.x + r * 0.5 * cos(a), y: c.y + r * 0.5 * sin(a)).rotated(by: a))
        }
        return path
    }
}

// MARK: - No location yet

/// With no location: one rose, a soft light, and the words (owner pick
/// "N2", 2026-12-10); the same for both designs.
struct PrayerEmptyRose {
    let center: CGPoint
    let radius: CGFloat

    init(family: WidgetFamily, size: CGSize, k: CGFloat, rtl: Bool) {
        switch family {
        case .systemSmall:
            center = CGPoint(x: size.width / 2, y: 60 * k + (size.height - 170 * k) / 2); radius = 24 * k
        case .systemLarge, .systemExtraLarge:
            center = CGPoint(x: size.width / 2, y: 150 * k + (size.height - 382 * k) / 2); radius = 52 * k
        default:
            center = CGPoint(x: rtl ? size.width - 86 * k : 86 * k, y: size.height / 2); radius = 34 * k
        }
    }
}

struct PrayerCelestialEmptyWidgetView: View {
    let entry: PrayerWidgetEntry
    let family: WidgetFamily

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.widgetRenderingMode) private var renderingMode

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let tinted = renderingMode != .fullColor
            let colors = tinted ? PrayerGarlandColors.tinted : PrayerGarlandColors.resolve(entry.settings.appearance, scheme: colorScheme)
            let f = PrayerFaceContext.make(entry, family: family, size: size, colors: colors, tinted: tinted)
            let k = f.k
            let rose = PrayerEmptyRose(family: family, size: size, k: k, rtl: f.rtl)
            let (title, body): (CGFloat, CGFloat) = switch family {
            case .systemSmall: (15, 11)
            case .systemLarge, .systemExtraLarge: (24, 14)
            default: (20, 13)
            }
            let words = VStack(alignment: family == .systemMedium ? .leading : .center, spacing: 4 * k) {
                Text(f.format.string("setTitle")).font(f.font(title, bold: true)).foregroundColor(colors.ink)
                Text(f.format.string("setBody")).font(f.font(body)).foregroundColor(colors.muted)
            }
            .multilineTextAlignment(family == .systemMedium ? .leading : .center)
            .lineLimit(3)
            .minimumScaleFactor(0.7)
            ZStack {
                Canvas { ctx, _ in
                    PrayerGarlandDraw.rose(ctx, rose.center, rose.radius, colors,
                                           alpha: 0.85, bloom: 0.3, rotation: 8, glowAlpha: 0.45)
                }
                .environment(\.layoutDirection, .leftToRight)
                .widgetAccentable()
                switch family {
                case .systemMedium:
                    HStack(spacing: 0) {
                        Spacer(minLength: 170 * k).frame(maxWidth: 170 * k)
                        words
                        Spacer(minLength: 22 * k)
                    }
                    .environment(\.layoutDirection, f.rtl ? .rightToLeft : .leftToRight)
                default:
                    VStack {
                        Spacer()
                        words
                    }
                    .padding(.horizontal, (family == .systemSmall ? 14 : 40) * k)
                    .padding(.bottom, (family == .systemSmall ? 16 : 46) * k + (size.height - PrayerFaceContext.design(family).height * k) / 2)
                }
            }
            .frame(width: size.width, height: size.height)
        }
    }
}
