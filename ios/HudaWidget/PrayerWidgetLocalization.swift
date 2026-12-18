import Foundation

enum PrayerWidgetLocalization {
    static let supportedLanguages = [
        "en", "ar", "tr", "fr", "es", "de", "ru", "ur", "ms", "bn",
    ]

    private static let translations: [String: [String: String]] = [
        "huda": [
            "en": "Huda", "ar": "هُدَى", "tr": "Huda", "fr": "Huda",
            "es": "Huda", "de": "Huda", "ru": "Худа", "ur": "ہدیٰ",
            "ms": "Huda", "bn": "হুদা",
        ],
        "fajr": [
            "en": "Fajr", "ar": "الفجر", "tr": "İmsak", "fr": "Fajr",
            "es": "Fajr", "de": "Fadschr", "ru": "Фаджр", "ur": "فجر",
            "ms": "Subuh", "bn": "ফজর",
        ],
        "sunrise": [
            "en": "Sunrise", "ar": "الشروق", "tr": "Güneş", "fr": "Lever du soleil",
            "es": "Amanecer", "de": "Sonnenaufgang", "ru": "Восход", "ur": "طلوع",
            "ms": "Syuruk", "bn": "সূর্যোদয়",
        ],
        "shurooq": [
            "en": "Shurooq", "ar": "الشروق", "tr": "Güneş", "fr": "Lever du soleil",
            "es": "Amanecer", "de": "Sonnenaufgang", "ru": "Восход", "ur": "طلوع",
            "ms": "Syuruk", "bn": "সূর্যোদয়",
        ],
        "dhuhr": [
            "en": "Dhuhr", "ar": "الظهر", "tr": "Öğle", "fr": "Dhouhr",
            "es": "Dhuhr", "de": "Dhuhr", "ru": "Зухр", "ur": "ظہر",
            "ms": "Zohor", "bn": "যোহর",
        ],
        "asr": [
            "en": "Asr", "ar": "العصر", "tr": "İkindi", "fr": "Asr",
            "es": "Asr", "de": "Asr", "ru": "Аср", "ur": "عصر",
            "ms": "Asar", "bn": "আসর",
        ],
        "maghrib": [
            "en": "Maghrib", "ar": "المغرب", "tr": "Akşam", "fr": "Maghrib",
            "es": "Magrib", "de": "Maghrib", "ru": "Магриб", "ur": "مغرب",
            "ms": "Maghrib", "bn": "মাগরিব",
        ],
        "isha": [
            "en": "Isha", "ar": "العشاء", "tr": "Yatsı", "fr": "Icha",
            "es": "Isha", "de": "Ischa", "ru": "Иша", "ur": "عشاء",
            "ms": "Isyak", "bn": "ইশা",
        ],
        "next_prayer": [
            "en": "Next prayer", "ar": "الصلاة القادمة", "tr": "Sonraki namaz",
            "fr": "Prochaine prière", "es": "Próxima oración", "de": "Nächstes Gebet",
            "ru": "Следующая молитва", "ur": "اگلی نماز", "ms": "Solat seterusnya",
            "bn": "পরবর্তী নামাজ",
        ],
        "todays_path": [
            "en": "Today's path", "ar": "مسار اليوم", "tr": "Bugünün akışı",
            "fr": "Parcours du jour", "es": "Ruta de hoy", "de": "Heutiger Verlauf",
            "ru": "Путь сегодня", "ur": "آج کا سفر", "ms": "Laluan hari ini",
            "bn": "আজকের পথ",
        ],
        "previous_prayer": [
            "en": "Previous", "ar": "السابقة", "tr": "Önceki",
            "fr": "Précédent", "es": "Anterior", "de": "Vorherig",
            "ru": "Предыдущая", "ur": "پچھلی", "ms": "Sebelum",
            "bn": "পূর্ববর্তী",
        ],
        "in_word": [
            "en": "in", "ar": "خلال", "tr": "içinde",
            "fr": "dans", "es": "en", "de": "in",
            "ru": "через", "ur": "میں", "ms": "dalam",
            "bn": "এ",
        ],
        "remaining_until": [
            "en": "Remaining until",
            "ar": "باقي على",
            "tr": "Kalan süre",
            "fr": "Restant avant",
            "es": "Queda para",
            "de": "Verbleibend bis",
            "ru": "Осталось до",
            "ur": "باقی ہے",
            "ms": "Baki hingga",
            "bn": "বাকি আছে",
        ],
        "last_third_night": [
            "en": "Last third",
            "ar": "الثلث الأخير",
            "tr": "Son üçte bir",
            "fr": "Dernier tiers",
            "es": "Último tercio",
            "de": "Letztes Drittel",
            "ru": "Последняя треть",
            "ur": "آخری تہائی",
            "ms": "Sepertiga akhir",
            "bn": "শেষ তৃতীয়াংশ",
        ],
        "middle_of_night": [
            "en": "Midnight",
            "ar": "منتصف الليل",
            "tr": "Gece yarısı",
            "fr": "Minuit",
            "es": "Medianoche",
            "de": "Mitternacht",
            "ru": "Полночь",
            "ur": "آدھی رات",
            "ms": "Tengah malam",
            "bn": "মধ্যরাত",
        ],
        "current": [
            "en": "Current", "ar": "الحالية", "tr": "Şu an",
            "fr": "Actuelle", "es": "Actual", "de": "Aktuell",
            "ru": "Текущая", "ur": "موجودہ", "ms": "Semasa",
            "bn": "বর্তমান",
        ],
        "remaining": [
            "en": "Remaining", "ar": "الوقت المتبقي", "tr": "Kalan",
            "fr": "Restant", "es": "Restante", "de": "Verbleibend",
            "ru": "Осталось", "ur": "باقی", "ms": "Berbaki",
            "bn": "বাকি",
        ],
        "prayer_table": [
            "en": "Prayer table", "ar": "جدول الصلاة", "tr": "Namaz tablosu",
            "fr": "Table des prières", "es": "Tabla de oración",
            "de": "Gebetsübersicht", "ru": "Расписание молитв",
            "ur": "نماز کا جدول", "ms": "Jadual solat", "bn": "নামাজের তালিকা",
        ],
        "schedule": [
            "en": "Daily arc", "ar": "مسار اليوم", "tr": "Günlük akış",
            "fr": "Cycle du jour", "es": "Ciclo diario", "de": "Tagesbogen",
            "ru": "Ритм дня", "ur": "روزانہ اوقات", "ms": "Kitaran harian",
            "bn": "দৈনিক সময়সূচি",
        ],
        "empty_message": [
            "en": "Open the Prayer Time page to set your location",
            "ar": "افتح صفحة مواقيت الصلاة لتحديد موقعك",
            "tr": "Konumunuzu ayarlamak için Namaz Vakitleri sayfasını açın",
            "fr": "Ouvrez la page des horaires de prière pour définir votre position",
            "es": "Abre la página de horarios de oración para establecer tu ubicación",
            "de": "Öffnen Sie die Gebetszeiten-Seite, um Ihren Standort festzulegen",
            "ru": "Откройте страницу времён молитв, чтобы указать местоположение",
            "ur": "اپنا مقام مقرر کرنے کے لیے نماز کے اوقات کا صفحہ کھولیں",
            "ms": "Buka halaman Waktu Solat untuk menetapkan lokasi anda",
            "bn": "আপনার অবস্থান সেট করতে নামাজের সময় পৃষ্ঠা খুলুন",
        ],
    ]

    static func string(_ key: String, language: String) -> String {
        let lang = canonical(language)
        if let value = translations[key]?[lang] {
            return value
        }
        return translations[key]?["en"] ?? key
    }

    static func prayerName(_ prayer: Prayer, language: String) -> String {
        let key = switch prayer {
        case .fajr: "fajr"
        case .sunrise: "sunrise"
        case .dhuhr: "dhuhr"
        case .asr: "asr"
        case .maghrib: "maghrib"
        case .isha: "isha"
        }
        return string(key, language: language)
    }

    private static func canonical(_ language: String) -> String {
        let lower = language.lowercased()
        if supportedLanguages.contains(lower) { return lower }
        let prefix = String(lower.prefix(2))
        if supportedLanguages.contains(prefix) { return prefix }
        return "en"
    }

    static func canonicalKey(_ language: String) -> String {
        canonical(language)
    }

    static func isRTL(language: String) -> Bool {
        let lang = canonical(language)
        return lang == "ar" || lang == "ur"
    }
}

enum PrayerTimeFormatter {
    static var deviceUses24HourClock: Bool {
        let pattern = DateFormatter.dateFormat(
            fromTemplate: "j",
            options: 0,
            locale: .current
        ) ?? "h a"
        return !pattern.contains("a")
    }

    static func formatDevice(
        _ date: Date,
        useArabicNumerals: Bool,
        languageCode: String,
        format: PrayerWidgetTimeFormat = .system,
        timeZone: TimeZone = .current
    ) -> String {
        let formatter = DateFormatter()
        formatter.timeZone = timeZone
        formatter.locale = Locale(identifier: languageCode)
        let uses24HourClock: Bool = switch format {
        case .system: deviceUses24HourClock
        case .twelveHour: false
        case .twentyFourHour: true
        }
        formatter.dateFormat = uses24HourClock ? "HH:mm" : "h:mm a"
        return applyNumerals(
            formatter.string(from: date),
            useArabicNumerals: useArabicNumerals
        )
    }

    static func format(
        _ date: Date,
        useArabicNumerals: Bool,
        format: PrayerWidgetTimeFormat = .system,
        timeZone: TimeZone = .current
    ) -> String {
        formatDevice(
            date,
            useArabicNumerals: useArabicNumerals,
            languageCode: Locale.current.identifier,
            format: format,
            timeZone: timeZone
        )
    }

    static func format12(
        _ date: Date,
        useArabicNumerals: Bool,
        timeZone: TimeZone = .current
    ) -> String {
        let formatter = DateFormatter()
        formatter.timeZone = timeZone
        formatter.dateFormat = "h:mm"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        return applyNumerals(
            formatter.string(from: date),
            useArabicNumerals: useArabicNumerals
        )
    }

    static func format12WithMeridiem(
        _ date: Date,
        useArabicNumerals: Bool,
        languageCode: String,
        timeZone: TimeZone = .current
    ) -> String {
        let formatter = DateFormatter()
        formatter.timeZone = timeZone
        formatter.dateFormat = "h:mm a"
        formatter.locale = Locale(identifier: languageCode)
        return applyNumerals(
            formatter.string(from: date),
            useArabicNumerals: useArabicNumerals
        )
    }

    static func formatISODate(
        _ date: Date,
        useArabicNumerals: Bool,
        timeZone: TimeZone = .current
    ) -> String {
        let formatter = DateFormatter()
        formatter.timeZone = timeZone
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        return applyNumerals(
            formatter.string(from: date),
            useArabicNumerals: useArabicNumerals
        )
    }

    static func formatDayOfWeek(
        _ date: Date,
        languageCode: String,
        timeZone: TimeZone = .current
    ) -> String {
        let formatter = DateFormatter()
        formatter.timeZone = timeZone
        formatter.dateFormat = "EEEE"
        formatter.locale = Locale(identifier: languageCode)
        return formatter.string(from: date)
    }

    static func formatCompactRelative(
        from start: Date,
        to end: Date,
        useArabicNumerals: Bool,
        languageCode: String
    ) -> String {
        let interval = max(0, end.timeIntervalSince(start))
        let formatter = DateComponentsFormatter()
        formatter.unitsStyle = .abbreviated
        formatter.allowedUnits = [.hour, .minute]
        formatter.zeroFormattingBehavior = .dropLeading
        formatter.maximumUnitCount = 2

        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(
            identifier: useArabicNumerals ? "ar" : languageCode
        )
        formatter.calendar = calendar

        if let rendered = formatter.string(from: interval), !rendered.isEmpty {
            return applyNumerals(
                rendered,
                useArabicNumerals: useArabicNumerals
            )
        }
        let minutes = Int(interval / 60)
        let fallback = DateComponentsFormatter()
        fallback.unitsStyle = .abbreviated
        fallback.allowedUnits = [.minute]
        fallback.calendar = calendar
        return applyNumerals(
            fallback.string(from: TimeInterval(minutes * 60)) ?? "",
            useArabicNumerals: useArabicNumerals
        )
    }

    static func applyNumerals(
        _ value: String,
        useArabicNumerals: Bool
    ) -> String {
        guard useArabicNumerals else { return value }
        let western = Array("0123456789")
        let arabic = Array("٠١٢٣٤٥٦٧٨٩")
        return String(value.map { character in
            guard let index = western.firstIndex(of: character) else {
                return character
            }
            return arabic[index]
        })
    }
}

// MARK: - The garland's words

/// What the app sends for the widget to write (`appearance.text`): its
/// strings in the widget's language, the digit system and clock, and each
/// day's dates (Gregorian and Hijri with the user's adjustment), already in
/// those digits. See `PrayerWidgetText` in `prayer_widget_style.dart`.
struct PrayerWidgetText {
    let language: String
    let rtl: Bool
    let digits: String
    let use24Hour: Bool
    let strings: [String: String]
    let days: [String: [String: String]]

    init?(_ raw: Any?) {
        guard let root = raw as? [String: Any],
              let strings = root["strings"] as? [String: String]
        else { return nil }
        language = root["language"] as? String ?? "en"
        rtl = root["rtl"] as? Bool ?? PrayerWidgetLocalization.isRTL(language: language)
        digits = root["digits"] as? String ?? "western"
        use24Hour = root["use24h"] as? Bool ?? false
        self.strings = strings
        days = root["days"] as? [String: [String: String]] ?? [:]
    }
}

/// Formats the widget's numbers, times, names and dates the way the app
/// does (`HudaFormat`, and `MacPrayerFormat` on the Mac): the Numerals
/// setting, Huda's own AM/PM words, Jumuʿah on a Friday Dhuhr.
struct PrayerWidgetFormat {
    let text: PrayerWidgetText?
    let language: String
    let use24Hour: Bool
    let digitSystem: String
    let timeZone: TimeZone

    init(settings: PrayerWidgetSettings) {
        let text = settings.appearance.text
        self.text = text
        language = PrayerWidgetLocalization.canonicalKey(text?.language ?? settings.effectiveLanguage)
        timeZone = settings.displayTimeZone
        if let text {
            use24Hour = text.use24Hour
            digitSystem = text.digits
        } else {
            use24Hour = switch settings.timeFormat {
            case .system: PrayerTimeFormatter.deviceUses24HourClock
            case .twelveHour: false
            case .twentyFourHour: true
            }
            digitSystem = settings.useArabicNumerals ? "arabicIndic" : "western"
        }
    }

    var isRTL: Bool { text?.rtl ?? PrayerWidgetLocalization.isRTL(language: language) }

    /// The locale the system's live timer draws its digits in.
    var timerLocale: Locale {
        let numbers = switch digitSystem {
        case "arabicIndic": "arab"
        case "urdu": "arabext"
        case "bengali": "beng"
        default: "latn"
        }
        return Locale(identifier: "\(language)@numbers=\(numbers)")
    }

    private static let digitSets: [String: [Character]] = [
        "arabicIndic": Array("٠١٢٣٤٥٦٧٨٩"),
        "urdu": Array("۰۱۲۳۴۵۶۷۸۹"),
        "bengali": Array("০১২৩৪৫৬৭৮৯"),
    ]
    private static let arabicScriptNumber = try! NSRegularExpression(
        pattern: "[\u{0660}-\u{0669}\u{06F0}-\u{06F9}]+(?:[:.,\u{066B}\u{066C}/][\u{0660}-\u{0669}\u{06F0}-\u{06F9}]+)*")

    /// Western digits to the chosen digits. Arabic-script digits in a
    /// left-to-right language get a left-to-right mark after each number, so
    /// bidi keeps two numbers in order.
    func digits(_ ascii: String) -> String {
        guard let set = Self.digitSets[digitSystem] else { return ascii }
        let mapped = String(ascii.map { ch in ch.isASCII ? ch.wholeNumberValue.map { set[$0] } ?? ch : ch })
        let marks = (digitSystem == "arabicIndic" || digitSystem == "urdu")
            && !["ar", "ur", "fa", "he"].contains(language)
        guard marks else { return mapped }
        return Self.arabicScriptNumber.stringByReplacingMatches(
            in: mapped, range: NSRange(mapped.startIndex..., in: mapped), withTemplate: "$0\u{200E}")
    }

    /// A string sent by the app, or the widget's own table before the first
    /// sync.
    func string(_ key: String) -> String {
        if let value = text?.strings[key], !value.isEmpty { return value }
        return Self.fallback[key]?[language] ?? Self.fallback[key]?["en"]
            ?? PrayerWidgetLocalization.string(key, language: language)
    }

    /// [template] with `{time}`/`{prayer}` filled in.
    func string(_ key: String, time: String? = nil, prayer: String? = nil) -> String {
        var value = string(key)
        if let time { value = value.replacingOccurrences(of: "{time}", with: time) }
        if let prayer { value = value.replacingOccurrences(of: "{prayer}", with: prayer) }
        return value
    }

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar
    }

    /// The prayer's name on that day: Jumuʿah for a Friday Dhuhr, judged in
    /// the prayer location's time zone.
    func prayerName(_ prayer: Prayer, on date: Date) -> String {
        if prayer == .dhuhr, calendar.component(.weekday, from: date) == 6 {
            return string("jumuah")
        }
        if text == nil { return PrayerWidgetLocalization.prayerName(prayer, language: language) }
        return string(String(describing: prayer))
    }

    /// The clock and its day period: ("5:10", "PM") or ("17:10", nil).
    func clockParts(_ date: Date) -> (time: String, period: String?) {
        let hour = calendar.component(.hour, from: date)
        let minute = calendar.component(.minute, from: date)
        let mm = minute < 10 ? "0\(minute)" : "\(minute)"
        if use24Hour { return (digits("\(hour < 10 ? "0" : "")\(hour):\(mm)"), nil) }
        let twelve = hour % 12 == 0 ? 12 : hour % 12
        return (digits("\(twelve):\(mm)"), hour < 12 ? string("am") : string("pm"))
    }

    /// Whether this language writes the period before the clock (Turkish).
    var periodFirst: Bool {
        let template = string("timeWithPeriod")
        guard let t = template.range(of: "{time}"), let p = template.range(of: "{period}") else { return false }
        return p.lowerBound < t.lowerBound
    }

    /// "17:10", "5:10 PM", "٥:١٠ م", "ÖS 5:10".
    func time(_ date: Date) -> String {
        let parts = clockParts(date)
        guard let period = parts.period else { return parts.time }
        return string("timeWithPeriod").replacingOccurrences(of: "{time}", with: parts.time)
            .replacingOccurrences(of: "{period}", with: period)
    }

    /// The remaining time without seconds, for places the live timer can't
    /// go: "1:11", "0:44".
    func duration(_ interval: TimeInterval) -> String {
        let minutes = max(0, Int((interval / 60).rounded(.up)))
        let mm = minutes % 60
        return digits("\(minutes / 60):\(mm < 10 ? "0" : "")\(mm)")
    }

    /// The day's words: weekday, weekdayShort, date ("10 December"),
    /// dateShort, day, hijri, hijriShort; formatted here when the app hasn't
    /// sent them (Hijri then by the Umm al-Qura calendar, unadjusted).
    func day(_ date: Date) -> [String: String] {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        let key = String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
        if let sent = text?.days[key] { return sent }
        func format(_ template: String, _ cal: Calendar.Identifier = .gregorian) -> String {
            let formatter = DateFormatter()
            formatter.calendar = Calendar(identifier: cal)
            formatter.locale = Locale(identifier: "\(language)@numbers=latn")
            formatter.timeZone = timeZone
            formatter.setLocalizedDateFormatFromTemplate(template)
            return digits(formatter.string(from: date))
        }
        return [
            "weekday": format("EEEE"),
            "weekdayShort": format("EEE"),
            "date": format("dMMMM"),
            "dateShort": format("dMMM"),
            "day": digits("\(c.day ?? 1)"),
            "hijri": format("dMMMMy", .islamicUmmAlQura),
            "hijriShort": format("dMMMM", .islamicUmmAlQura),
        ]
    }

    /// Before the first sync only: the words the app would send.
    private static let fallback: [String: [String: String]] = [
        "am": ["en": "AM", "ar": "ص", "ur": "صبح", "bn": "AM", "tr": "ÖÖ"],
        "pm": ["en": "PM", "ar": "م", "ur": "شام", "bn": "PM", "tr": "ÖS"],
        "timeWithPeriod": ["en": "{time}\u{00A0}{period}", "tr": "{period}\u{00A0}{time}"],
        "jumuah": ["en": "Jumu'ah", "ar": "الجمعة", "tr": "Cuma", "ur": "جمعہ", "bn": "জুমা",
                   "ms": "Jumaat", "ru": "Джума", "de": "Dschumu'a", "fr": "Joumou’a", "es": "Yumu'a"],
        "atTime": ["en": "at {time}", "ar": "الساعة {time}"],
        "inTime": ["en": "in {time}", "ar": "بعد {time}"],
        "prayerInTime": ["en": "{prayer} in {time}", "ar": "{prayer} بعد {time}"],
        "untilIqamah": ["en": "until iqamah", "ar": "حتى الإقامة"],
        "iqamahInTime": ["en": "iqamah in {time}", "ar": "الإقامة بعد {time}"],
        "middleOfNight": ["en": "Middle of the night", "ar": "منتصف الليل"],
        "lastThird": ["en": "Last third", "ar": "الثلث الأخير"],
        "setTitle": ["en": "Set your location", "ar": "حدد موقعك"],
        "setBody": ["en": "Open Huda to show today’s prayer times.", "ar": "افتح هدى لعرض مواقيت اليوم."],
        "verify": ["en": "Location to verify · open Huda", "ar": "تحقق من الموقع · افتح هدى"],
        "verifyShort": ["en": "Location to verify", "ar": "تحقق من الموقع"],
    ]
}

/// Which line from the Qur'an or Sunnah suits this moment (the Mac
/// companion's `lineKey`, owner 2026-12-08): nil while the sun is rising or
/// when times are missing. [today] holds the civil day's times;
/// [yesterdayMaghrib] and [tomorrowFajr] bound the night.
enum PrayerWidgetVoice {
    static func lineKey(
        at now: Date,
        today: [Prayer: Date],
        yesterdayMaghrib: Date?,
        tomorrowFajr: Date?,
        iqamah: PrayerIqamahWindows,
        countdown: PrayerWidgetCountdownMode,
        current: (prayer: Prayer, date: Date)?,
        upcoming: Date?,
        friday: Bool
    ) -> String? {
        if countdown == .countdown, let upcoming, upcoming.timeIntervalSince(now) <= 10 * 60 { return "wudu" }
        if countdown == .elapsed, let current {
            if now.timeIntervalSince(current.date) < 4 * 60 { return "adhan" }
            return current.prayer == .fajr ? "fajrSunnah" : "iqamah"
        }
        guard let fajr = today[.fajr], let sunrise = today[.sunrise], let dhuhr = today[.dhuhr],
              let asr = today[.asr], let maghrib = today[.maghrib], let isha = today[.isha]
        else { return nil }
        func end(_ prayer: Prayer, _ time: Date) -> Date {
            time.addingTimeInterval(iqamah.window(for: prayer))
        }
        func within(_ start: Date, _ stop: Date) -> Bool { now >= start && now < stop }
        let minute: TimeInterval = 60
        if within(end(.fajr, fajr), sunrise) { return "morning" }
        if within(sunrise, sunrise + 20 * minute) { return nil }
        if within(sunrise + 20 * minute, dhuhr - 45 * minute) { return friday ? "kahf" : "duha" }
        if within(dhuhr - 45 * minute, dhuhr) { return friday ? "salawat" : "beforeDhuhr" }
        if within(end(.dhuhr, dhuhr), asr - 45 * minute) { return friday ? "salawat" : "middle" }
        if within(asr - 45 * minute, asr) { return "beforeAsr" }
        if within(end(.asr, asr), maghrib) { return friday ? "fridayHour" : "evening" }
        if within(end(.maghrib, maghrib), isha) { return "afterMaghrib" }
        let ishaEnd = end(.isha, isha)
        if within(ishaEnd, ishaEnd + 120 * minute) { return "witr" }
        let night: (start: Date, end: Date)
        if now < fajr {
            night = (yesterdayMaghrib ?? maghrib.addingTimeInterval(-86_400), fajr)
        } else if now >= ishaEnd {
            night = (maghrib, tomorrowFajr ?? fajr.addingTimeInterval(86_400))
        } else {
            return nil
        }
        let lastThird = night.end.addingTimeInterval(-night.end.timeIntervalSince(night.start) / 3)
        return now >= lastThird ? "lastThird" : "kursi"
    }

    /// The moments the line changes, so the timeline can carry them.
    static func boundaries(
        today: [Prayer: Date],
        yesterdayMaghrib: Date?,
        tomorrowFajr: Date?,
        iqamah: PrayerIqamahWindows
    ) -> [Date] {
        guard let fajr = today[.fajr], let sunrise = today[.sunrise], let dhuhr = today[.dhuhr],
              let asr = today[.asr], let maghrib = today[.maghrib], let isha = today[.isha]
        else { return [] }
        let minute: TimeInterval = 60
        var points = [sunrise + 20 * minute, dhuhr - 45 * minute, asr - 45 * minute]
        for (prayer, time) in [(Prayer.fajr, fajr), (.dhuhr, dhuhr), (.asr, asr), (.maghrib, maghrib), (.isha, isha)] {
            points.append(time - 10 * minute)
            points.append(time + 4 * minute)
        }
        let ishaEnd = isha.addingTimeInterval(iqamah.window(for: .isha))
        points.append(ishaEnd + 120 * minute)
        if let yesterdayMaghrib {
            points.append(fajr.addingTimeInterval(-fajr.timeIntervalSince(yesterdayMaghrib) / 3))
        }
        if let tomorrowFajr {
            points.append(tomorrowFajr.addingTimeInterval(-tomorrowFajr.timeIntervalSince(maghrib) / 3))
        }
        return points
    }
}
