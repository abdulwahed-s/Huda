import SwiftUI
import WidgetKit

struct PrayerWidgetEntry: TimelineEntry {
    let date: Date
    let settings: PrayerWidgetSettings

    let currentPrayer: Prayer?
    let currentPrayerDate: Date?
    let previousPrayer: Prayer?
    let previousPrayerDate: Date?
    let upcomingPrayer: Prayer?
    let upcomingPrayerDate: Date?
    let followingPrayer: Prayer?
    let followingPrayerDate: Date?
    let dayPrayers: [(Prayer, Date)]
    let middleOfNight: Date?
    let lastThirdOfNight: Date?
    let countdownMode: PrayerWidgetCountdownMode
    let countdownStateEnd: Date?
    let isEmptyState: Bool
    /// The line from the Qur'an or Sunnah for this moment (large widget).
    var lineKey: String? = nil

    /// How far the wait has come, 0 to 1: from the prayer that began to the
    /// coming one, or to the end of the iqamah while it counts to it. The
    /// garland's roses open with it.
    var progress: Double {
        guard let start = currentPrayerDate, let end = countdownTargetDate else { return 0 }
        let span = end.timeIntervalSince(start)
        guard span > 0 else { return 1 }
        return min(1, max(0, date.timeIntervalSince(start) / span))
    }

    var nextPrayer: Prayer? {
        countdownMode == .elapsed ? currentPrayer : upcomingPrayer
    }

    var nextPrayerDate: Date? {
        countdownMode == .elapsed ? currentPrayerDate : upcomingPrayerDate
    }

    var displayedPrayer: Prayer? {
        nextPrayer
    }

    var displayedPrayerDate: Date? {
        nextPrayerDate
    }

    var countdownStartDate: Date? {
        countdownMode == .elapsed ? currentPrayerDate : date
    }

    var countdownTargetDate: Date? {
        countdownMode == .elapsed ? countdownStateEnd : upcomingPrayerDate
    }

    var countdownCountsDown: Bool {
        countdownMode == .countdown
    }

    var countdownPrefix: String {
        countdownCountsDown ? "−" : "+"
    }

    var countdownShowsHours: Bool {
        guard countdownCountsDown,
              let target = countdownTargetDate else { return false }
        return target.timeIntervalSince(date) >= 60 * 60
    }

    var displayedPrayerLabelKey: String {
        countdownMode == .elapsed ? "current" : "next_prayer"
    }

    static func placeholder(settings: PrayerWidgetSettings) -> PrayerWidgetEntry {
        let now = Date()
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = settings.displayTimeZone
        let startOfDay = calendar.startOfDay(for: now)
        func time(_ hour: Int, _ minute: Int) -> Date {
            calendar.date(
                bySettingHour: hour,
                minute: minute,
                second: 0,
                of: startOfDay
            ) ?? now
        }

        let fajr = time(4, 36)
        let sunrise = time(5, 51)
        let dhuhr = time(12, 8)
        let asr = time(15, 33)
        let maghrib = time(18, 24)
        let isha = time(19, 39)
        return PrayerWidgetEntry(
            date: time(14, 31),
            settings: settings,
            currentPrayer: .dhuhr,
            currentPrayerDate: dhuhr,
            previousPrayer: .fajr,
            previousPrayerDate: fajr,
            upcomingPrayer: .asr,
            upcomingPrayerDate: asr,
            followingPrayer: .maghrib,
            followingPrayerDate: maghrib,
            dayPrayers: [
                (.fajr, fajr),
                (.sunrise, sunrise),
                (.dhuhr, dhuhr),
                (.asr, asr),
                (.maghrib, maghrib),
                (.isha, isha),
            ],
            middleOfNight: nil,
            lastThirdOfNight: nil,
            countdownMode: .countdown,
            countdownStateEnd: asr,
            isEmptyState: false,
            lineKey: "middle"
        )
    }

    static func empty(settings: PrayerWidgetSettings) -> PrayerWidgetEntry {
        PrayerWidgetEntry(
            date: Date(),
            settings: settings,
            currentPrayer: nil,
            currentPrayerDate: nil,
            previousPrayer: nil,
            previousPrayerDate: nil,
            upcomingPrayer: nil,
            upcomingPrayerDate: nil,
            followingPrayer: nil,
            followingPrayerDate: nil,
            dayPrayers: [],
            middleOfNight: nil,
            lastThirdOfNight: nil,
            countdownMode: .countdown,
            countdownStateEnd: nil,
            isEmptyState: true
        )
    }
}

struct PrayerWidgetProvider: TimelineProvider {
    private static let timelineHorizon: TimeInterval = 7 * 24 * 60 * 60
    #if os(macOS)
    private static let reloadInterval: TimeInterval = 30 * 60
    #else
    private static let reloadInterval: TimeInterval = 12 * 60 * 60
    #endif
    private static let maximumEntryCount = 120

    func placeholder(in _: Context) -> PrayerWidgetEntry {
        registerWidgetFonts()
        let settings = PrayerWidgetDataLoader.loadSettings()
        return PrayerWidgetEntry.placeholder(settings: settings)
    }

    func getSnapshot(in context: Context, completion: @escaping (PrayerWidgetEntry) -> Void) {
        registerWidgetFonts()
        if context.isPreview {
            completion(placeholder(in: context))
            return
        }
        completion(
            buildEntries(now: Date(), maximumEntries: 1).first
                ?? placeholder(in: context)
        )
    }

    func getTimeline(in _: Context, completion: @escaping (Timeline<PrayerWidgetEntry>) -> Void) {
        registerWidgetFonts()
        let now = Date()
        let entries = buildEntries(now: now, maximumEntries: Self.maximumEntryCount)
        if entries.isEmpty || entries.allSatisfy(\.isEmptyState) {
            let settings = PrayerWidgetDataLoader.loadSettings()
            let fallback = PrayerWidgetEntry.empty(settings: settings)
            let nextRefresh = now.addingTimeInterval(60 * 60)
            completion(Timeline(entries: [fallback], policy: .after(nextRefresh)))
            return
        }
        completion(Timeline(
            entries: entries,
            policy: .after(now.addingTimeInterval(Self.reloadInterval))
        ))
    }

    private func registerWidgetFonts() {
        #if os(macOS)
        MacWidgetFonts.register()
        #endif
    }

    private func buildEntries(now: Date, maximumEntries: Int) -> [PrayerWidgetEntry] {
        let settings = PrayerWidgetDataLoader.loadSettings()

        guard let coordinates = settings.coordinates else {
            return [PrayerWidgetEntry.empty(settings: settings)]
        }

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = settings.displayTimeZone
        let startOfToday = calendar.startOfDay(for: now)
        let transitionStart = calendar.date(byAdding: .day, value: -1, to: startOfToday)
            ?? startOfToday
        let allTransitions = PrayerWidgetCalculator.transitions(
            coordinates: coordinates,
            settings: settings,
            startingAt: transitionStart,
            dayCount: 10
        )

        guard !allTransitions.isEmpty else {
            return [PrayerWidgetEntry.empty(settings: settings)]
        }

        var entries: [PrayerWidgetEntry] = []
        let resolverTransitions = allTransitions.map {
            PrayerWidgetTransition(prayer: $0.prayer, date: $0.date)
        }
        var timesByDay: [Date: PrayerWidgetDayTimes] = [:]
        var sunnahByDay: [Date: (middle: Date?, lastThird: Date?)] = [:]

        func cachedTimes(for date: Date) -> PrayerWidgetDayTimes? {
            let day = calendar.startOfDay(for: date)
            if let cached = timesByDay[day] {
                return cached
            }
            guard let computed = PrayerWidgetCalculator.computeTimes(
                coordinates: coordinates,
                date: day,
                settings: settings
            ) else {
                return nil
            }
            timesByDay[day] = computed
            return computed
        }

        func makeEntry(at activeFrom: Date) -> PrayerWidgetEntry? {
            guard let moment = PrayerWidgetStateResolver.resolve(
                now: activeFrom,
                transitions: resolverTransitions,
                iqamah: settings.iqamah
            ) else { return nil }
            let currentTransition = moment.latestStartedIndex.map {
                resolverTransitions[$0]
            }
            let previousTransition = moment.latestStartedIndex.flatMap {
                resolverTransitions.indices.contains($0 - 1)
                    ? resolverTransitions[$0 - 1]
                    : nil
            }
            let nextTransition = moment.nextIndex.map {
                resolverTransitions[$0]
            }
            let followingTransition = moment.nextIndex.flatMap {
                resolverTransitions.indices.contains($0 + 1)
                    ? resolverTransitions[$0 + 1]
                    : nil
            }

            let activeDayTimes = cachedTimes(for: moment.prayerDate)

            let dayPrayers: [(Prayer, Date)] = {
                guard let times = activeDayTimes else { return [] }
                return PrayerWidgetCalculator.displayMap(from: times)
            }()

            let civilTimes = cachedTimes(for: activeFrom)
            let nightAnchor: Date = {
                guard let fajr = civilTimes?.fajr, activeFrom < fajr else {
                    return activeFrom
                }
                return calendar.date(byAdding: .day, value: -1, to: activeFrom)
                    ?? activeFrom
            }()
            let anchorDay = calendar.startOfDay(for: nightAnchor)
            let sunnah: (middle: Date?, lastThird: Date?)
            if let cached = sunnahByDay[anchorDay] {
                sunnah = cached
            } else {
                sunnah = PrayerWidgetCalculator.sunnahTimes(
                    coordinates: coordinates,
                    settings: settings,
                    date: anchorDay
                )
                sunnahByDay[anchorDay] = sunnah
            }

            let civilDay = calendar.startOfDay(for: activeFrom)
            func dayMap(_ times: PrayerWidgetDayTimes?) -> [Prayer: Date] {
                guard let times else { return [:] }
                return Dictionary(uniqueKeysWithValues: PrayerWidgetCalculator.displayMap(from: times))
            }
            let yesterday = calendar.date(byAdding: .day, value: -1, to: civilDay).flatMap(cachedTimes(for:))
            let tomorrow = calendar.date(byAdding: .day, value: 1, to: civilDay).flatMap(cachedTimes(for:))
            let lineKey = PrayerWidgetVoice.lineKey(
                at: activeFrom,
                today: dayMap(civilTimes),
                yesterdayMaghrib: yesterday?.time(for: .maghrib),
                tomorrowFajr: tomorrow?.time(for: .fajr),
                iqamah: settings.iqamah,
                countdown: moment.mode,
                current: currentTransition.map { ($0.prayer, $0.date) },
                upcoming: nextTransition?.date,
                friday: calendar.component(.weekday, from: activeFrom) == 6
            )

            return PrayerWidgetEntry(
                date: activeFrom,
                settings: settings,
                currentPrayer: currentTransition?.prayer,
                currentPrayerDate: currentTransition?.date,
                previousPrayer: previousTransition?.prayer,
                previousPrayerDate: previousTransition?.date,
                upcomingPrayer: nextTransition?.prayer,
                upcomingPrayerDate: nextTransition?.date,
                followingPrayer: followingTransition?.prayer,
                followingPrayerDate: followingTransition?.date,
                dayPrayers: dayPrayers,
                middleOfNight: sunnah.middle,
                lastThirdOfNight: sunnah.lastThird,
                countdownMode: moment.mode,
                countdownStateEnd: moment.stateEnd,
                isEmptyState: false,
                lineKey: lineKey
            )
        }

        let horizon = now.addingTimeInterval(Self.timelineHorizon)
        let uniquePoints = PrayerWidgetStateResolver.activationPoints(
            now: now,
            through: horizon,
            transitions: resolverTransitions,
            iqamah: settings.iqamah
        )

        // The engine's points stay as they were (transitions, the hour
        // before each prayer, iqamah ends, up to the cap). On top, for the
        // next hours only: the garland's bloom steps, the moments the large
        // widget's line changes, and midnight (the day's date).
        var points = Array(uniquePoints.prefix(max(1, maximumEntries)))
        if maximumEntries > 1 {
            points = Self.withDetail(
                points,
                now: now,
                transitions: resolverTransitions,
                calendar: calendar,
                settings: settings,
                times: cachedTimes(for:)
            )
        }
        for at in points {
            if let entry = makeEntry(at: at) {
                entries.append(entry)
            }
        }

        return entries
    }
}

extension PrayerWidgetProvider {
    /// How far ahead the extra points go: past the next reload on iOS.
    static let detailWindow: TimeInterval = 13 * 60 * 60
    /// Steps between two prayers at which the garland opens a little more.
    static let bloomSteps = 6

    static func withDetail(
        _ base: [Date],
        now: Date,
        transitions: [PrayerWidgetTransition],
        calendar: Calendar,
        settings: PrayerWidgetSettings,
        times: (Date) -> PrayerWidgetDayTimes?
    ) -> [Date] {
        let end = now.addingTimeInterval(detailWindow)
        var extra: [Date] = []
        // Bloom: between each prayer (or iqamah end) and the next prayer.
        let starts = transitions.filter { $0.prayer != .sunrise }
        for (index, start) in starts.enumerated() where index + 1 < starts.count {
            let next = starts[index + 1].date
            guard next > now, start.date < end else { continue }
            let window = settings.iqamah.window(for: start.prayer)
            if window > 0 {
                extra += [start.date.addingTimeInterval(window / 3), start.date.addingTimeInterval(window * 2 / 3)]
            }
            let from = start.date.addingTimeInterval(window)
            for step in 1..<bloomSteps {
                extra.append(from.addingTimeInterval(next.timeIntervalSince(from) * Double(step) / Double(bloomSteps)))
            }
        }
        // The line and the date.
        var day = calendar.startOfDay(for: now)
        while day < end {
            func map(_ date: Date) -> [Prayer: Date] {
                guard let t = times(date) else { return [:] }
                return Dictionary(uniqueKeysWithValues: PrayerWidgetCalculator.displayMap(from: t))
            }
            let yesterday = calendar.date(byAdding: .day, value: -1, to: day) ?? day
            let tomorrow = calendar.date(byAdding: .day, value: 1, to: day) ?? day
            extra += PrayerWidgetVoice.boundaries(
                today: map(day),
                yesterdayMaghrib: map(yesterday)[.maghrib],
                tomorrowFajr: map(tomorrow)[.fajr],
                iqamah: settings.iqamah
            )
            extra.append(tomorrow)
            day = tomorrow
        }
        let detail = extra.filter { $0 > now && $0 <= end }
        return Array(Set(base + detail)).sorted()
    }
}

struct HudaPrayerWidget: Widget {
    let kind: String = "HudaPrayerWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: PrayerWidgetProvider()) { entry in
            PrayerWidgetEntryView(entry: entry)
                .prayerWidgetContainerBackground {
                    PrayerWidgetFamilyBackground(entry: entry)
                }
                .widgetURL(URL(string: "huda://prayer_times?homeWidget"))
        }
        .configurationDisplayName("Huda — Prayer Times")
        .description("Prayer times and the next prayer at a glance.")
        .supportedFamilies(supportedFamilies)
        .contentMarginsDisabled()
    }

    private var supportedFamilies: [WidgetFamily] {
        var families: [WidgetFamily] = [.systemSmall, .systemMedium, .systemLarge]
        #if os(iOS)
            if #available(iOSApplicationExtension 16.0, *) {
                families.append(contentsOf: [
                    .accessoryCircular,
                    .accessoryInline,
                ])
            }
        #endif
        return families
    }
}

/// The plate (`PrayerPlate`): the palette's chrome deepened in dark, the
/// page tinted in light, lit from above and by the next prayer's rose, with
/// a hairline rim. Off ("transparent background") the garland sits on the
/// wallpaper.
struct PrayerWidgetBackground: View {
    let entry: PrayerWidgetEntry

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.widgetFamily) private var widgetFamily

    var body: some View {
        if entry.settings.backgroundEnabled {
            let colors = PrayerGarlandColors.resolve(entry.settings.appearance, scheme: colorScheme)
            Canvas { ctx, size in
                let f = PrayerFaceContext.make(entry, family: widgetFamily, size: size, colors: colors, tinted: false)
                PrayerPlate.draw(ctx, size: size, colors: colors,
                                 light: PrayerPlate.light(f, family: widgetFamily, size: size),
                                 near: entry.isEmptyState ? 0.25 : entry.progress)
            }
            .environment(\.layoutDirection, .leftToRight)
            .overlay(ContainerRelativeShape().strokeBorder(colors.rim, lineWidth: 1))
        } else {
            Color.clear
        }
    }
}

private struct PrayerWidgetFamilyBackground: View {
    let entry: PrayerWidgetEntry

    @Environment(\.widgetFamily) private var widgetFamily
    @Environment(\.widgetRenderingMode) private var renderingMode

    var body: some View {
        switch widgetFamily {
        case .accessoryCircular:
            if renderingMode == .fullColor {
                PrayerWidgetBackground(entry: entry)
                    .clipShape(Circle())
                    .padding(1)
            } else {
                // Lock Screen accessories are rendered as a vibrant mask. Keep
                // the themed artwork out of that mask so it cannot become a
                // bright, opaque shape after system processing.
                Color.clear
            }
        case .accessoryInline:
            Color.clear
        default:
            PrayerWidgetBackground(entry: entry)
                .clipShape(ContainerRelativeShape())
        }
    }
}

struct PrayerWidgetEntryView: View {
    var entry: PrayerWidgetEntry
    @Environment(\.widgetFamily) var widgetFamily

    var body: some View {
        if entry.isEmptyState {
            switch widgetFamily {
            case .accessoryCircular, .accessoryRectangular, .accessoryInline:
                PrayerWidgetEmptyView(entry: entry, family: widgetFamily)
            default:
                PrayerCelestialEmptyWidgetView(entry: entry, family: widgetFamily)
            }
        } else {
            switch widgetFamily {
            case .accessoryCircular:
                PrayerAccessoryCircularView(entry: entry)
            case .accessoryRectangular:
                PrayerAccessoryRectangularView(entry: entry, segment: .early)
            case .accessoryInline:
                PrayerAccessoryInlineView(entry: entry)
            default:
                PrayerCelestialWidgetView(entry: entry, family: widgetFamily)
            }
        }
    }
}

#if os(iOS)
struct HudaEarlyPrayerTimesWidget: Widget {
    let kind = "HudaEarlyPrayerTimesWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: PrayerWidgetProvider()) { entry in
            PrayerAccessoryScheduleEntryView(entry: entry, segment: .early)
                .prayerWidgetContainerBackground {
                    PrayerAccessoryContainerBackground(entry: entry)
                }
                .widgetURL(URL(string: "huda://prayer_times?homeWidget"))
        }
        .configurationDisplayName("Huda — Fajr to Dhuhr")
        .description("Fajr, Shurooq, and Dhuhr in a compact three-row schedule.")
        .supportedFamilies([.accessoryRectangular])
    }
}

struct HudaLatePrayerTimesWidget: Widget {
    let kind = "HudaLatePrayerTimesWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: PrayerWidgetProvider()) { entry in
            PrayerAccessoryScheduleEntryView(entry: entry, segment: .late)
                .prayerWidgetContainerBackground {
                    PrayerAccessoryContainerBackground(entry: entry)
                }
                .widgetURL(URL(string: "huda://prayer_times?homeWidget"))
        }
        .configurationDisplayName("Huda — Asr to Isha")
        .description("Asr, Maghrib, and Isha in a compact three-row schedule.")
        .supportedFamilies([.accessoryRectangular])
    }
}

struct HudaPrayerPathWidget: Widget {
    let kind = "HudaPrayerPathWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: PrayerWidgetProvider()) { entry in
            PrayerAccessoryPathEntryView(entry: entry)
                .prayerWidgetContainerBackground {
                    PrayerAccessoryContainerBackground(entry: entry)
                }
                .widgetURL(URL(string: "huda://prayer_times?homeWidget"))
        }
        .configurationDisplayName("Huda — Today's Path")
        .description("The current, next, and following prayers with a live countdown.")
        .supportedFamilies([.accessoryRectangular])
    }
}

struct HudaPrayerAlmanacWidget: Widget {
    let kind = "HudaPrayerAlmanacWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: PrayerWidgetProvider()) { entry in
            PrayerAccessoryAlmanacEntryView(entry: entry)
                .prayerWidgetContainerBackground {
                    PrayerAccessoryContainerBackground(entry: entry)
                }
                .widgetURL(URL(string: "huda://prayer_times?homeWidget"))
        }
        .configurationDisplayName("Huda — Prayer Almanac")
        .description("The date, next prayer, prayer time, and a live countdown.")
        .supportedFamilies([.accessoryRectangular])
    }
}
#endif

private extension View {
    @ViewBuilder
    func prayerWidgetContainerBackground(
        @ViewBuilder background: () -> some View
    ) -> some View {
        #if os(macOS)
        containerBackground(for: .widget, content: background)
        #else
        if #available(iOSApplicationExtension 17.0, *) {
            containerBackground(for: .widget, content: background)
        } else {
            self.background(background())
        }
        #endif
    }
}

/// Keeps decorative artwork in WidgetKit's removable background layer. Lock
/// Screen accessories use `.vibrant`, while tinted/clear widgets use
/// `.accented`; neither mode should receive a full-size foreground color mask.
#if os(iOS)
private struct PrayerAccessoryContainerBackground: View {
    let entry: PrayerWidgetEntry

    @Environment(\.widgetRenderingMode) private var renderingMode

    var body: some View {
        switch renderingMode {
        case .fullColor:
            PrayerWidgetBackground(entry: entry)
                .clipShape(ContainerRelativeShape())
        case .accented, .vibrant:
            Color.clear
        default:
            Color.clear
        }
    }
}

private struct PrayerAccessoryScheduleEntryView: View {
    let entry: PrayerWidgetEntry
    let segment: PrayerAccessoryScheduleSegment

    var body: some View {
        PrayerAccessoryPanel {
            if entry.isEmptyState {
                PrayerWidgetEmptyView(entry: entry, family: .accessoryRectangular)
            } else {
                PrayerAccessoryRectangularView(entry: entry, segment: segment)
            }
        }
    }
}

private struct PrayerAccessoryPathEntryView: View {
    let entry: PrayerWidgetEntry

    var body: some View {
        PrayerAccessoryPanel {
            if entry.isEmptyState {
                PrayerWidgetEmptyView(entry: entry, family: .accessoryRectangular)
            } else {
                PrayerAccessoryPathView(entry: entry)
            }
        }
    }
}

private struct PrayerAccessoryAlmanacEntryView: View {
    let entry: PrayerWidgetEntry

    var body: some View {
        PrayerAccessoryPanel {
            if entry.isEmptyState {
                PrayerWidgetEmptyView(entry: entry, family: .accessoryRectangular)
            } else {
                PrayerAccessoryAlmanacView(entry: entry)
            }
        }
    }
}

private struct PrayerAccessoryPanel<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        // WidgetKit supplies context-appropriate content margins. There must be
        // no full-size foreground fill here: in `.vibrant` it would be converted
        // into the nearly opaque white material seen in the Lock Screen failure.
        content
            .padding(.horizontal, 2)
    }
}
#endif
