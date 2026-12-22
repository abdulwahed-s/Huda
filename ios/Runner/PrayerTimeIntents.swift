import Foundation
import AppIntents
import AlarmKit

@available(iOS 16.0, *)
enum HudaPrayerName: String, AppEnum {
  case fajr, sunrise, dhuhr, asr, maghrib, isha
  static var typeDisplayRepresentation: TypeDisplayRepresentation = "Prayer"
  static var caseDisplayRepresentations: [Self: DisplayRepresentation] = [
    .fajr: "Fajr", .sunrise: "Sunrise", .dhuhr: "Dhuhr", .asr: "Asr", .maghrib: "Maghrib", .isha: "Isha"
  ]
}

@available(iOS 16.0, *)
struct HudaPrayerTimeResult: AppEntity {
  static var typeDisplayRepresentation: TypeDisplayRepresentation = "Prayer time"
  static var defaultQuery = HudaPrayerTimeQuery()
  let id: String
  @Property(title: "Prayer") var prayer: String
  @Property(title: "Time") var time: Date
  @Property(title: "Location") var location: String
  @Property(title: "Time zone") var timeZone: String
  var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(prayer)", subtitle: "\(location)") }
  init(name: String, time: Date, schedule: IOSPrayerSchedule, strings: [String: String]) {
    id = "\(schedule.location.revision)/\(name)/\(time.timeIntervalSince1970)"
    self.prayer = HudaPrayerSpeech(strings: strings, zone: schedule.location.zone, locale: schedule.localeCode)
      .name(name, at: time)
    self.time = time
    location = schedule.location.locality ?? schedule.location.countryName ?? schedule.location.timeZoneId
    timeZone = schedule.location.timeZoneId
  }
}

@available(iOS 16.0, *)
struct HudaPrayerTimeQuery: EntityQuery {
  func entities(for identifiers: [String]) async throws -> [HudaPrayerTimeResult] {
    let configuration = try PrayerIntentCalculation.configuration()
    let schedule = configuration.schedule!
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = schedule.location.zone
    return (-8...21).flatMap { delta -> [HudaPrayerTimeResult] in
      guard let day = calendar.date(byAdding: .day, value: delta, to: Date()) else { return [] }
      let times = schedule.times(on: day)
      return IOSPrayerSchedule.names.compactMap { name in
        times[name].map { HudaPrayerTimeResult(name: name, time: $0, schedule: schedule, strings: configuration.strings) }
      }
    }
      .filter { identifiers.contains($0.id) }
  }
}

@available(iOS 16.0, *)
enum PrayerIntentCalculation {
  static func configuration() throws -> IOSPrayerConfiguration {
    guard let directory = IOSPrayerStore.sharedDirectory,
      let configuration = try? IOSPrayerStore(directory: directory).load().configuration,
      configuration.schedule != nil else { throw IOSPrayerIntentError.setupRequired }
    return configuration
  }
  static func speech(_ configuration: IOSPrayerConfiguration) -> HudaPrayerSpeech {
    let schedule = configuration.schedule!
    return HudaPrayerSpeech(strings: configuration.strings, zone: schedule.location.zone, locale: schedule.localeCode)
  }
}

enum IOSPrayerIntentError: Error, LocalizedError {
  case setupRequired, unavailable
  var errorDescription: String? {
    switch self {
    case .setupRequired: return NSLocalizedString("Open Huda and set up your prayer location first.", comment: "Prayer intent setup")
    case .unavailable: return NSLocalizedString("This prayer time is unavailable for the selected date.", comment: "Prayer intent calculation")
    }
  }
}

@available(iOS 16.0, *)
struct GetNextHudaPrayerIntent: AppIntent {
  static var title: LocalizedStringResource = "Get Next Prayer"
  static var description = IntentDescription("Get the next prayer using Huda's accepted location and calculation settings.")
  func perform() async throws -> some IntentResult & ReturnsValue<HudaPrayerTimeResult> & ProvidesDialog {
    let configuration = try PrayerIntentCalculation.configuration()
    let schedule = configuration.schedule!
    guard let next = schedule.events(from: Date(), revision: configuration.revision, signature: configuration.configurationSignature).first
    else { throw IOSPrayerIntentError.unavailable }
    let result = HudaPrayerTimeResult(name: next.prayer, time: next.instant, schedule: schedule, strings: configuration.strings)
    let dialog = PrayerIntentCalculation.speech(configuration).next(result.prayer, at: result.time, place: result.location)
    return .result(value: result, dialog: IntentDialog(stringLiteral: dialog))
  }
}

@available(iOS 16.0, *)
struct GetHudaPrayerTimeIntent: AppIntent {
  static var title: LocalizedStringResource = "Get Prayer Time"
  @Parameter(title: "Prayer") var prayer: HudaPrayerName
  @Parameter(title: "Date") var date: Date?
  @Parameter(title: "Next occurrence", default: false) var nextOccurrence: Bool
  func perform() async throws -> some IntentResult & ReturnsValue<HudaPrayerTimeResult> & ProvidesDialog {
    let configuration = try PrayerIntentCalculation.configuration()
    let schedule = configuration.schedule!
    let instant: Date?
    if nextOccurrence {
      var calendar = Calendar(identifier: .gregorian)
      calendar.timeZone = schedule.location.zone
      let now = Date()
      instant = (-7...21).compactMap { delta -> Date? in
        guard let day = calendar.date(byAdding: .day, value: delta, to: now) else { return nil }
        return schedule.times(on: day)[prayer.rawValue]
      }.filter { $0 > now }.min()
    } else { instant = schedule.times(on: date ?? Date())[prayer.rawValue] }
    guard let instant else { throw IOSPrayerIntentError.unavailable }
    let result = HudaPrayerTimeResult(name: prayer.rawValue, time: instant, schedule: schedule, strings: configuration.strings)
    let dialog = PrayerIntentCalculation.speech(configuration).on(result.prayer, at: result.time, place: result.location)
    return .result(value: result, dialog: IntentDialog(stringLiteral: dialog))
  }
}

@available(iOS 16.0, *)
struct GetTodayHudaPrayerTimesIntent: AppIntent {
  static var title: LocalizedStringResource = "Get Today's Prayer Times"
  func perform() async throws -> some IntentResult & ReturnsValue<[HudaPrayerTimeResult]> & ProvidesDialog {
    let configuration = try PrayerIntentCalculation.configuration()
    let schedule = configuration.schedule!
    let times = schedule.times(on: Date())
    let results = IOSPrayerSchedule.names.compactMap { name in
      times[name].map { HudaPrayerTimeResult(name: name, time: $0, schedule: schedule, strings: configuration.strings) }
    }
    let speech = PrayerIntentCalculation.speech(configuration)
    let place = results.first?.location ?? schedule.location.timeZoneId
    let dialog = speech.today(results.map { ($0.prayer, $0.time) }, place: place)
    return .result(value: results, dialog: IntentDialog(stringLiteral: dialog))
  }
}

@available(iOS 16.0, *)
struct OpenHudaPrayerTimesIntent: AppIntent {
  static var title: LocalizedStringResource = "Open Prayer Times"
  static var openAppWhenRun = true
  func perform() async throws -> some IntentResult {
    UserDefaults(suiteName: "group.hudaHomeApp")?.set(true, forKey: "iosPrayerOpenTimes")
    return .result()
  }
}

@available(iOS 16.0, *)
struct HudaPrayerShortcuts: AppShortcutsProvider {
  static var appShortcuts: [AppShortcut] {
    AppShortcut(intent: GetNextHudaPrayerIntent(), phrases: ["When is the next prayer in \(.applicationName)"], shortTitle: "Next Prayer", systemImageName: "sun.horizon")
    AppShortcut(intent: GetHudaPrayerTimeIntent(), phrases: ["What time is \(\.$prayer) in \(.applicationName)"], shortTitle: "Prayer Time", systemImageName: "clock")
    AppShortcut(intent: GetTodayHudaPrayerTimesIntent(), phrases: ["Today's prayer times in \(.applicationName)"], shortTitle: "Today's Prayers", systemImageName: "calendar")
    AppShortcut(intent: OpenHudaPrayerTimesIntent(), phrases: ["Open prayer times in \(.applicationName)"], shortTitle: "Open Prayers", systemImageName: "sun.max")
  }
}

@available(iOS 26.0, *)
struct StopHudaPrayerAlarmIntent: LiveActivityIntent {
  static var title: LocalizedStringResource = "Stop Prayer Alarm"
  @Parameter(title: "Alarm") var alarmID: String
  @Parameter(title: "Occurrence") var occurrenceKey: String
  init() {}
  init(alarmID: String, occurrenceKey: String) { self.alarmID = alarmID; self.occurrenceKey = occurrenceKey }
  func perform() async throws -> some IntentResult {
    if let id = UUID(uuidString: alarmID) {
      try await IOSPrayerService.shared.observe(key: occurrenceKey, outcome: "stopped", alarmID: id)
    }
    return .result()
  }
}

/// The alarm's "Open Huda" button: stops the adhan and opens prayer times.
@available(iOS 26.0, *)
struct OpenHudaPrayerAlarmIntent: LiveActivityIntent {
  static var title: LocalizedStringResource = "Open Huda"
  static var openAppWhenRun = true
  @Parameter(title: "Alarm") var alarmID: String
  @Parameter(title: "Occurrence") var occurrenceKey: String
  init() {}
  init(alarmID: String, occurrenceKey: String) { self.alarmID = alarmID; self.occurrenceKey = occurrenceKey }
  func perform() async throws -> some IntentResult {
    UserDefaults(suiteName: "group.hudaHomeApp")?.set(true, forKey: "iosPrayerOpenTimes")
    if let id = UUID(uuidString: alarmID) {
      try? await IOSPrayerService.shared.observe(key: occurrenceKey, outcome: "stopped", alarmID: id)
    }
    return .result()
  }
}

// MARK: - Siri's answers (Foundation only; tested in local/ios/Runner/HudaPrayerSpeechTest.swift)

/// Siri's and Shortcuts' answers as sentences in the app's words, from the
/// strings Huda sends with its presentation: the app's language, Numerals,
/// 12/24 h with Huda's AM/PM words, and Jumuʿah for a Friday Dhuhr in the
/// prayer location's zone. English when Huda hasn't sent them yet.
struct HudaPrayerSpeech {
  let strings: [String: String]
  let zone: TimeZone
  let locale: String
  var now = Date()
  /// The phone's 12/24 h, when the app's setting follows it.
  var device24Hour = !(DateFormatter.dateFormat(fromTemplate: "j", options: 0, locale: .current) ?? "h a").contains("a")

  private static let english: [String: String] = [
    "am": "AM", "pm": "PM", "timeWithPeriod": "{time} {period}", "jumuah": "Jumuʿah",
    "inHoursMinutes": "in {hours} h {minutes} min", "inHours": "in {hours} h", "inMinutes": "in {minutes} min",
    "siriNext": "{prayer} is at {time} in {place}, {left}.",
    "siriToday": "{prayer} today is at {time} in {place}.",
    "siriTomorrow": "{prayer} tomorrow is at {time} in {place}.",
    "siriOnDate": "{prayer} on {date} is at {time} in {place}.",
    "siriTodayList": "Today in {place}: {times}.",
  ]
  private static let zeros: [String: UInt32] = ["arabicIndic": 0x0660, "urdu": 0x06F0, "bengali": 0x09E6]

  private func word(_ key: String) -> String {
    if let value = strings[key], !value.isEmpty { return value }
    return Self.english[key] ?? key
  }
  private var calendar: Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = zone
    return calendar
  }
  private var language: String { String(locale.split(whereSeparator: { $0 == "-" || $0 == "_" }).first ?? "en") }

  /// ASCII digits in the app's Numerals.
  func digits(_ text: String) -> String {
    guard let zero = strings["digits"].flatMap({ Self.zeros[$0] }) else { return text }
    return String(String.UnicodeScalarView(text.unicodeScalars.map { scalar in
      (48...57).contains(scalar.value) ? Unicode.Scalar(zero + scalar.value - 48)! : scalar
    }))
  }

  /// The prayer's name that day: Jumuʿah for a Friday Dhuhr.
  func name(_ prayer: String, at time: Date) -> String {
    if prayer == "dhuhr", calendar.component(.weekday, from: time) == 6 { return word("jumuah") }
    return strings[prayer].flatMap { $0.isEmpty ? nil : $0 } ?? prayer.capitalized
  }

  /// "3:06 PM" in Huda's words, or "15:06".
  func clock(_ time: Date) -> String {
    let parts = calendar.dateComponents([.hour, .minute], from: time)
    let hour = parts.hour ?? 0, minute = parts.minute ?? 0
    let mm = minute < 10 ? "0\(minute)" : "\(minute)"
    let use24 = strings["use24h"].map { $0 == "true" } ?? device24Hour
    if use24 { return digits("\(hour):\(mm)") }
    let twelve = hour % 12 == 0 ? 12 : hour % 12
    return word("timeWithPeriod").replacingOccurrences(of: "{time}", with: digits("\(twelve):\(mm)"))
      .replacingOccurrences(of: "{period}", with: word(hour < 12 ? "am" : "pm"))
  }

  /// "in 1 h 12 min", rounded up to the minute.
  func left(until time: Date) -> String {
    let minutes = max(0, Int((time.timeIntervalSince(now) / 60).rounded(.up)))
    let hours = minutes / 60, rest = minutes % 60
    let template = hours == 0 ? word("inMinutes") : rest == 0 ? word("inHours") : word("inHoursMinutes")
    return template.replacingOccurrences(of: "{hours}", with: digits("\(hours)"))
      .replacingOccurrences(of: "{minutes}", with: digits("\(hours == 0 ? minutes : rest)"))
  }

  private func fill(_ key: String, _ values: [String: String]) -> String {
    values.reduce(word(key)) { $0.replacingOccurrences(of: "{\($1.key)}", with: $1.value) }
  }

  /// "Jumuʿah is at 12:05 PM in Muscat, in 1 h 12 min."
  func next(_ prayer: String, at time: Date, place: String) -> String {
    fill("siriNext", ["prayer": prayer, "time": clock(time), "place": place, "left": left(until: time)])
  }

  /// "Fajr tomorrow is at 5:19 AM in Muscat.", or today, or on a date.
  func on(_ prayer: String, at time: Date, place: String) -> String {
    let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: now),
      to: calendar.startOfDay(for: time)).day ?? 0
    let values = ["prayer": prayer, "time": clock(time), "place": place]
    switch days {
    case 0: return fill("siriToday", values)
    case 1: return fill("siriTomorrow", values)
    default:
      let formatter = DateFormatter()
      formatter.locale = Locale(identifier: "\(locale)@numbers=latn")
      formatter.timeZone = zone
      formatter.setLocalizedDateFormatFromTemplate("EEEEMMMMd")
      return fill("siriOnDate", values.merging(["date": digits(formatter.string(from: time))]) { $1 })
    }
  }

  /// "Today in Muscat: Fajr 5:18 AM, Sunrise 6:38 AM, …"
  func today(_ times: [(String, Date)], place: String) -> String {
    let separator = ["ar", "ur", "fa"].contains(language) ? "، " : ", "
    let list = times.map { "\($0.0) \(clock($0.1))" }.joined(separator: separator)
    return fill("siriTodayList", ["place": place, "times": list])
  }
}
