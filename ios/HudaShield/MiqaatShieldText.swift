import Foundation

/// What the Miqaat Screen Time shield says and which colours it uses, from
/// what Huda keeps in the app group: the look (`NativeMiqaatLook` in
/// Flutter: palette, language, Numerals, Time format, words), today's
/// windows and the minutes spent in Huda as it last went to the background.
/// Foundation only, so it's testable without the shield extension.
struct MiqaatShieldText {
    static let lookKey = "miqaat_shield_look"
    static let slotsKey = "miqaat_shield_slots"

    /// One light-or-dark set of shield colours, as 0xAARRGGBB.
    struct Palette: Equatable {
        var background: UInt32, ink: UInt32, sub: UInt32, button: UInt32
        var buttonInk: UInt32, gilt: UInt32, wood: UInt32, glow: UInt32

        /// Huda's default palette (teal), as `NativeMiqaatLook` derives it.
        static let fallbackDark = Palette(background: 0xFF071D1C, ink: 0xFFF7F3EA, sub: 0xB8F7F3EA, button: 0xFF1A6B65,
                                          buttonInk: 0xFFF7F3EA, gilt: 0xFFDECB7C, wood: 0xFF092422, glow: 0xFFADB376)
        static let fallbackLight = Palette(background: 0xFFECEDEC, ink: 0xFF1A1C1B, sub: 0xA81A1C1B, button: 0xFF0E3936,
                                           buttonInk: 0xFFF7F3EA, gilt: 0xFF806C1E, wood: 0xFFE2E6E5, glow: 0xFF806C1E)

        init(background: UInt32, ink: UInt32, sub: UInt32, button: UInt32, buttonInk: UInt32, gilt: UInt32, wood: UInt32, glow: UInt32) {
            self.background = background; self.ink = ink; self.sub = sub; self.button = button
            self.buttonInk = buttonInk; self.gilt = gilt; self.wood = wood; self.glow = glow
        }

        init?(_ any: Any?) {
            guard let o = any as? [String: Any] else { return nil }
            func c(_ key: String) -> UInt32? {
                guard let hex = (o[key] as? String)?.replacingOccurrences(of: "#", with: ""), hex.count == 8 else { return nil }
                return UInt32(hex, radix: 16)
            }
            guard let background = c("background"), let ink = c("ink"), let sub = c("sub"), let button = c("button"),
                  let buttonInk = c("buttonInk"), let gilt = c("gilt"), let wood = c("wood"), let glow = c("glow") else { return nil }
            self.init(background: background, ink: ink, sub: sub, button: button, buttonInk: buttonInk, gilt: gilt, wood: wood, glow: glow)
        }
    }

    struct Progress { var seconds: Int; var goalMinutes: Int; var slotId: String?; var completed: Bool }
    struct Window { var id: String; var endMinutes: Int }

    let strings: [String: String]
    let digits: String
    let use24h: Bool?
    let language: String?
    let dark: Palette
    let light: Palette

    init(lookJSON: String?) {
        let json = lookJSON.flatMap { $0.data(using: .utf8) }
            .flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }
            .flatMap { ($0["version"] as? Int) == 1 ? $0 : nil }
        strings = (json?["strings"] as? [String: String]) ?? [:]
        digits = (json?["digits"] as? String).flatMap { Self.zeros[$0] != nil ? $0 : nil } ?? "western"
        use24h = json?["use24h"] as? Bool
        language = json?["language"] as? String
        let shield = json?["shield"] as? [String: Any]
        dark = Palette(shield?["dark"]) ?? .fallbackDark
        light = Palette(shield?["light"]) ?? .fallbackLight
    }

    private static let zeros: [String: UInt32] = ["western": 0x30, "arabicIndic": 0x660, "urdu": 0x6F0, "bengali": 0x9E6]

    func digits(_ text: String) -> String {
        guard let zero = Self.zeros[digits], zero != 0x30 else { return text }
        return String(String.UnicodeScalarView(text.unicodeScalars.map { scalar in
            (0x30...0x39).contains(scalar.value) ? Unicode.Scalar(zero + scalar.value - 0x30)! : scalar
        }))
    }

    /// "6:00 AM", "٦:٠٠ ص" or "06:00", from minutes after midnight.
    func clock(_ minutes: Int, device24h: Bool, am: String, pm: String) -> String {
        let hour = minutes / 60 % 24
        let minute = String(format: "%02d", minutes % 60)
        if use24h ?? device24h { return digits(String(format: "%02d", hour) + ":" + minute) }
        let h12 = hour % 12 == 0 ? 12 : hour % 12
        return (strings["timeWithPeriod"] ?? "{time}\u{00A0}{period}")
            .replacingOccurrences(of: "{time}", with: digits("\(h12):\(minute)"))
            .replacingOccurrences(of: "{period}", with: hour < 12 ? (strings["am"] ?? am) : (strings["pm"] ?? pm))
    }

    /// The window that's on now (same rule as Miqaat Lock in the app: ISO
    /// weekdays, an end before the start runs past midnight).
    static func activeWindow(slotsJSON: String?, now: Date, calendar: Calendar = .current) -> Window? {
        guard let data = slotsJSON?.data(using: .utf8),
              let slots = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else { return nil }
        let current = calendar.component(.hour, from: now) * 60 + calendar.component(.minute, from: now)
        let weekday = calendar.component(.weekday, from: now)
        let iso = weekday == 1 ? 7 : weekday - 1
        for slot in slots {
            guard let sh = slot["startHour"] as? Int, let sm = slot["startMinute"] as? Int,
                  let eh = slot["endHour"] as? Int, let em = slot["endMinute"] as? Int else { continue }
            if let days = slot["weekdays"] as? [Int], !days.isEmpty, !days.contains(iso) { continue }
            let start = sh * 60 + sm, end = eh * 60 + em
            let on = end < start ? (current >= start || current < end) : (current >= start && current < end)
            if on { return Window(id: slot["id"] as? String ?? "", endMinutes: end) }
        }
        return nil
    }

    /// The shield's subtitle: minutes in Huda this window (as of when Huda
    /// last went to the background), how to continue, and the window's end.
    /// [fallback] gives the bundled string for a key, with `%n$@` holes.
    func subtitle(progress: Progress, window: Window?, device24h: Bool, am: String, pm: String,
                  fallback: (String) -> String) -> String {
        let goal = max(1, progress.goalMinutes)
        let forThisWindow = window == nil || progress.slotId == nil || progress.slotId == window?.id
        let seconds = forThisWindow ? min(max(0, progress.seconds), goal * 60) : 0
        if forThisWindow && (progress.completed || seconds >= goal * 60) {
            return strings["shieldDone"] ?? fallback("miqaat_shield_done")
        }
        let done = digits("\(seconds / 60)"), total = digits("\(goal)")
        if let window {
            let end = clock(window.endMinutes, device24h: device24h, am: am, pm: pm)
            if let template = strings["shieldSubtitle"] {
                return template.replacingOccurrences(of: "{done}", with: done)
                    .replacingOccurrences(of: "{goal}", with: total).replacingOccurrences(of: "{time}", with: end)
            }
            return String(format: fallback("miqaat_shield_subtitle"), done, total, end)
        }
        if let template = strings["shieldSubtitleNoEnd"] {
            return template.replacingOccurrences(of: "{done}", with: done).replacingOccurrences(of: "{goal}", with: total)
        }
        return String(format: fallback("miqaat_shield_subtitle_no_end"), done, total)
    }

    func title(fallback: (String) -> String) -> String { strings["shieldTitle"] ?? fallback("miqaat_lock_title") }
    func close(fallback: (String) -> String) -> String { strings["close"] ?? fallback("miqaat_shield_close") }
}
