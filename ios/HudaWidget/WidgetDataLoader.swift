import Foundation
import SwiftUI

enum QuranWidgetSize: String, Codable {
    case small
    case medium
    case large
}

struct QuranWidgetVerse: Codable {
    let id: String
    let surah: Int
    let ayah: Int
    let widgetSizes: Set<QuranWidgetSize>
    let arabic: String
    let translations: [String: String]
}

struct QuranWidgetSurah: Codable {
    let displayNames: [String: String]
}

/// The widget's colours for one appearance ("gilt strapwork"). Computed in
/// Dart from the app's Lantern tokens (`QuranWidgetColors` in
/// quran_widget_style.dart) and sent as `quranWidgetColors`.
struct QuranWidgetColorSet {
    let field: Color
    let fieldEnd: Color
    let strapEdge: Color
    let strapFill: Color
    let medallion: Color
    let medallionEnd: Color
    let rim: Color
    let cartouche: Color
    let name: Color
    let ayah: Color
    let translation: Color
    let rosette: Color

    init?(json: [String: Any]?) {
        guard let json else { return nil }
        func color(_ key: String) -> Color? {
            guard let raw = json[key] as? String else { return nil }
            return Color(argbHex: raw)
        }
        guard let field = color("field"), let fieldEnd = color("fieldEnd"),
              let strapEdge = color("strapEdge"), let strapFill = color("strapFill"),
              let medallion = color("medallion"), let medallionEnd = color("medallionEnd"),
              let rim = color("rim"), let cartouche = color("cartouche"),
              let name = color("name"), let ayah = color("ayah"),
              let translation = color("translation"), let rosette = color("rosette")
        else { return nil }
        self.field = field
        self.fieldEnd = fieldEnd
        self.strapEdge = strapEdge
        self.strapFill = strapFill
        self.medallion = medallion
        self.medallionEnd = medallionEnd
        self.rim = rim
        self.cartouche = cartouche
        self.name = name
        self.ayah = ayah
        self.translation = translation
        self.rosette = rosette
    }
}

/// Both appearances, so the widget follows the device's light/dark switch.
struct QuranWidgetColors {
    let light: QuranWidgetColorSet
    let dark: QuranWidgetColorSet

    /// Teal, for before the app's first sync (same values the app computes).
    static let fallback: QuranWidgetColors = {
        let json = ##"{"light":{"field":"#FFD1DCDB","fieldEnd":"#FFBFD0CE","strapEdge":"#8C806C1E","strapFill":"#FFDFE6E5","medallion":"#FFF1F3F2","medallionEnd":"#FFF1F3F2","rim":"#FF806C1E","cartouche":"#FFF1F3F2","name":"#FF806C1E","ayah":"#FF0E3936","translation":"#B31A1C1B","rosette":"#FF806C1E"},"dark":{"field":"#FF0B2D2B","fieldEnd":"#FF114642","strapEdge":"#9EDECB7C","strapFill":"#FF0B2D2B","medallion":"#FF265348","medallionEnd":"#FF0B2D2B","rim":"#FFDECB7C","cartouche":"#FF0B2D2B","name":"#FFDECB7C","ayah":"#FFF7F3EA","translation":"#B8F7F3EA","rosette":"#FFDECB7C"}}"##
        return QuranWidgetColors(payload: json)!
    }()

    init?(payload: String?) {
        guard let data = payload?.data(using: .utf8),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let light = QuranWidgetColorSet(json: root["light"] as? [String: Any]),
              let dark = QuranWidgetColorSet(json: root["dark"] as? [String: Any])
        else { return nil }
        self.light = light
        self.dark = dark
    }

    func resolve(dark isDark: Bool) -> QuranWidgetColorSet { isDark ? dark : light }
}

extension Color {
    /// `#AARRGGBB` (or `#RRGGBB`).
    init?(argbHex raw: String) {
        let hex = raw.hasPrefix("#") ? String(raw.dropFirst()) : raw
        guard let value = UInt64(hex, radix: 16), hex.count == 8 || hex.count == 6 else { return nil }
        let argb = hex.count == 6 ? (0xFF00_0000 | value) : value
        self.init(
            .sRGB,
            red: Double((argb >> 16) & 0xFF) / 255,
            green: Double((argb >> 8) & 0xFF) / 255,
            blue: Double(argb & 0xFF) / 255,
            opacity: Double((argb >> 24) & 0xFF) / 255
        )
    }
}

struct QuranWidgetSnapshot {
    let verse: QuranWidgetVerse
    let translation: String?
    let translationLanguage: String?
    /// The surah's name in the app's language: shown once, in the cartouche.
    let surahName: String?
    /// The ayah's pattern (`QuranStrapGeometry.patterns`), from its place
    /// in the rotation: fixed per ayah, never the same twice running.
    let pattern: Int
    let appLanguage: String
    let colors: QuranWidgetColors
    /// `light`, `dark`, or `system` (follow the device).
    let appearance: String
    let ayahTextScale: CGFloat
    let translationTextScale: CGFloat
    let ayahBold: Bool
    let translationBold: Bool
}

/// Mirrors `QuranWidgetGeometry.cycle` / `patternAt` in quran_widget_style.dart.
enum QuranPatternCycle {
    static let cycle = [4, 5, 0, 6, 2, 7, 3, 8, 1, 9, 4, 10, 0, 11, 2, 12, 3]

    static func index(position: Int, count: Int) -> Int {
        var k = max(position, 0) % cycle.count
        if count > 1, position == count - 1, cycle[k] == cycle[0] {
            k = (k + 1) % cycle.count
        }
        return cycle[k]
    }
}

struct WidgetDataLoader {
    private static let appGroupId = "group.hudaHomeApp"
    private static let supportedLanguages = Set(["en", "tr", "fr", "de", "es", "ur", "ru", "ms", "bn"])

    private struct TranslationSource: Codable { let name: String }
    private struct Catalog: Codable {
        let surahs: [String: QuranWidgetSurah]?
        let sources: [String: TranslationSource]
        let verses: [QuranWidgetVerse]
    }

    private static let fallbackVerse = QuranWidgetVerse(
        id: "94:6",
        surah: 94,
        ayah: 6,
        widgetSizes: [.small, .medium, .large],
        arabic: "إِنَّ مَعَ ٱلۡعُسۡرِ يُسۡرٗا",
        translations: [
            "en": "Indeed, with hardship [will be] ease.",
            "tr": "Gerçekten, güçlükle beraber bir kolaylık vardır.",
            "fr": "A côté de la difficulté est, certes, une facilité!",
            "de": "gewiß, mit der Erschwernis ist Erleichterung.",
            "es": "¡La adversidad y la felicidad van a una!",
            "ur": "(اور) بے شک مشکل کے ساتھ آسانی ہے",
            "ru": "За каждой тягостью наступает облегчение.",
            "ms": "(Sekali lagi ditegaskan): bahawa sesungguhnya tiap-tiap kesukaran disertai kemudahan.",
            "bn": "নিশ্চয় কষ্টের সাথে স্বস্তি রয়েছে।",
        ]
    )

    private static let catalog: Catalog? = {
        guard let url = Bundle.main.url(forResource: "quran_widget_verses", withExtension: "json"),
            let data = try? Data(contentsOf: url)
        else { return nil }
        return try? JSONDecoder().decode(Catalog.self, from: data)
    }()

    private static var defaults: UserDefaults? { UserDefaults(suiteName: appGroupId) }

    static func snapshot(
        at date: Date = Date(),
        size: QuranWidgetSize
    ) -> QuranWidgetSnapshot {
        let data = catalog
        let catalogVerses = data?.verses.isEmpty == false ? data!.verses : [fallbackVerse]
        let eligibleVerses = catalogVerses.filter { $0.widgetSizes.contains(size) }
        let verses = eligibleVerses.isEmpty ? [fallbackVerse] : eligibleVerses
        let hour = Int64(floor(date.timeIntervalSince1970 / 3600))
        let offset = Int64(defaults?.integer(forKey: "quranWidgetRotationOffset") ?? 0)
        let rawIndex = (hour + offset) % Int64(verses.count)
        let index = Int(rawIndex >= 0 ? rawIndex : rawIndex + Int64(verses.count))
        let verse = verses[index]
        let language = resolvedLanguage()
        let appLanguage = resolvedAppLanguage()
        let names = data?.surahs?[String(verse.surah)]?.displayNames
        let surahName = (names?[appLanguage] ?? names?["en"]).flatMap { $0.isEmpty ? nil : $0 }
        return QuranWidgetSnapshot(
            verse: verse,
            translation: language.flatMap { verse.translations[$0] },
            translationLanguage: language,
            surahName: surahName,
            pattern: QuranPatternCycle.index(position: index, count: verses.count),
            appLanguage: appLanguage,
            colors: QuranWidgetColors(payload: defaults?.string(forKey: "quranWidgetColors"))
                ?? .fallback,
            appearance: defaults?.string(forKey: "quranWidgetAppearance") ?? "system",
            ayahTextScale: textScale(forKey: "quranWidgetAyahTextSize"),
            translationTextScale: textScale(forKey: "quranWidgetTranslationTextSize"),
            ayahBold: defaults?.bool(forKey: "quranWidgetAyahBold") ?? false,
            translationBold: defaults?.bool(forKey: "quranWidgetTranslationBold") ?? false
        )
    }

    private static func textScale(forKey key: String) -> CGFloat {
        let storedValue = defaults?.integer(forKey: key) ?? 0
        let percentage = storedValue == 0 ? 100 : min(max(storedValue, 70), 140)
        return CGFloat(percentage) / 100
    }

    private static func resolvedLanguage() -> String? {
        let selected = defaults?.string(forKey: "quranWidgetTranslationLanguage") ?? "auto"
        if selected != "auto" { return supportedLanguages.contains(selected) ? selected : "en" }
        let rawLocale = defaults?.string(forKey: "locale") ?? "en"
        let locale = rawLocale.split(whereSeparator: { $0 == "-" || $0 == "_" }).first.map(String.init) ?? "en"
        if locale == "ar" { return nil }
        return supportedLanguages.contains(locale) ? locale : "en"
    }

    private static func resolvedAppLanguage() -> String {
        let rawLocale = defaults?.string(forKey: "locale") ?? "en"
        let locale =
            rawLocale
            .split(whereSeparator: { $0 == "-" || $0 == "_" })
            .first
            .map { String($0).lowercased() } ?? "en"
        return supportedLanguages.contains(locale) || locale == "ar" ? locale : "en"
    }
}
