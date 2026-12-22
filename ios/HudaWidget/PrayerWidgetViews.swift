import SwiftUI
import WidgetKit

// The lock-screen accessories. The system tints them, so they are type and
// one small mark: the garland's rose (owner pick, 2026-12-10). The countdown
// is the system's live timer.

enum PrayerAccessoryScheduleSegment {
    case early
    case late

    var prayers: [Prayer] {
        switch self {
        case .early: [.fajr, .sunrise, .dhuhr]
        case .late: [.asr, .maghrib, .isha]
        }
    }
}

/// The garland's rose, small, for marking the coming prayer.
private struct PrayerRoseMark: View {
    var size: CGFloat = 9
    var bloom: CGFloat = 1

    var body: some View {
        Canvas { ctx, canvasSize in
            PrayerGarlandDraw.rose(
                ctx, CGPoint(x: canvasSize.width / 2, y: canvasSize.height / 2), size / 2,
                PrayerGarlandColors.tinted, alpha: 1, bloom: bloom, rotation: 11)
        }
        .frame(width: size, height: size)
    }
}

private extension PrayerWidgetEntry {
    var format: PrayerWidgetFormat { PrayerWidgetFormat(settings: settings) }

    var rtl: Bool { format.isRTL }

    var targetName: String {
        guard let prayer = displayedPrayer, let date = displayedPrayerDate else { return "" }
        return format.prayerName(prayer, on: date)
    }

    func isNext(_ prayer: Prayer, _ date: Date) -> Bool {
        guard let target = displayedPrayerDate else { return false }
        return prayer == displayedPrayer && abs(date.timeIntervalSince(target)) < 1
    }
}

/// A time with a small day period.
private func accessoryTime(_ format: PrayerWidgetFormat, _ date: Date, size: CGFloat, weight: Font.Weight) -> Text {
    let parts = format.clockParts(date)
    let clock = Text(parts.time).font(.system(size: size, weight: weight)).monospacedDigit()
    guard let period = parts.period else { return clock }
    let small = Text(period).font(.system(size: size * 0.72, weight: weight))
    return format.periodFirst ? small + Text("\u{00A0}") + clock : clock + Text("\u{00A0}") + small
}

private func accessoryCountdown(_ entry: PrayerWidgetEntry, size: CGFloat, weight: Font.Weight = .semibold) -> some View {
    PrayerCountdownText(entry: entry, format: entry.format)
        .font(.system(size: size, weight: weight))
        .lineLimit(1)
        .minimumScaleFactor(0.6)
}

/// Circular: a small wreath, opening as the prayer nears, round the
/// prayer's name and the countdown.
struct PrayerAccessoryCircularView: View {
    let entry: PrayerWidgetEntry

    var body: some View {
        ZStack {
            AccessoryWidgetBackground()
            Canvas { ctx, size in
                let r = min(size.width, size.height) / 2 - 5
                PrayerGarlandDraw.garland(
                    ctx, center: CGPoint(x: size.width / 2, y: size.height / 2), radius: r, roses: 12,
                    progress: entry.progress, colors: .tinted, rtl: entry.rtl, roseScale: 1.2)
            }
            .opacity(0.9)
            VStack(spacing: 0) {
                Text(entry.targetName)
                    .font(.system(size: 10, weight: .bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .opacity(0.85)
                accessoryCountdown(entry, size: 14)
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, 12)
        }
        .widgetAccentable()
    }
}

/// Rectangular: three prayers as a contents page, the coming one marked.
struct PrayerAccessoryRectangularView: View {
    let entry: PrayerWidgetEntry
    let segment: PrayerAccessoryScheduleSegment

    var body: some View {
        let format = entry.format
        let rows = segment.prayers.compactMap { prayer in
            entry.dayPrayers.first(where: { $0.0 == prayer })
        }
        VStack(alignment: .leading, spacing: 1) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                let next = entry.isNext(row.0, row.1)
                let passed = !next && row.1 <= entry.date
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    PrayerRoseMark(size: 9)
                        .opacity(next ? 1 : 0)
                    PrayerLeaderRow(
                        name: Text(format.prayerName(row.0, on: row.1))
                            .font(.system(size: 14, weight: next ? .bold : .regular)),
                        trailing: accessoryTime(format, row.1, size: 14, weight: next ? .bold : .regular),
                        color: .primary
                    )
                }
                .opacity(passed ? 0.5 : 1)
            }
        }
        .environment(\.layoutDirection, entry.rtl ? .rightToLeft : .leftToRight)
    }
}

/// Path: the prayer that began, the coming one, the one after, and the
/// countdown.
struct PrayerAccessoryPathView: View {
    let entry: PrayerWidgetEntry

    var body: some View {
        let format = entry.format
        let before = entry.countdownMode == .elapsed ? entry.previousPrayer.flatMap { p in entry.previousPrayerDate.map { (p, $0) } }
            : entry.currentPrayer.flatMap { p in entry.currentPrayerDate.map { (p, $0) } }
        let after = entry.countdownMode == .elapsed
            ? entry.upcomingPrayer.flatMap { p in entry.upcomingPrayerDate.map { (p, $0) } }
            : entry.followingPrayer.flatMap { p in entry.followingPrayerDate.map { (p, $0) } }
        VStack(spacing: 2) {
            HStack(alignment: .lastTextBaseline, spacing: 4) {
                // The rules are the most flexible children, so without
                // priorities the HStack splits the width evenly and the
                // coming prayer (the widest label) is cut first. The coming
                // prayer claims its width first, then its neighbours, and
                // the rules take what is left.
                if let before { Text(format.prayerName(before.0, on: before.1)).font(.system(size: 12)).opacity(0.8).layoutPriority(1) }
                rule
                HStack(spacing: 3) {
                    PrayerRoseMark(size: 8)
                    Text(entry.targetName).font(.system(size: 15, weight: .bold))
                }
                .layoutPriority(2)
                rule
                if let after { Text(format.prayerName(after.0, on: after.1)).font(.system(size: 12)).opacity(0.8).layoutPriority(1) }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            accessoryCountdown(entry, size: 22)
        }
        .environment(\.layoutDirection, entry.rtl ? .rightToLeft : .leftToRight)
    }

    private var rule: some View {
        Rectangle().frame(height: 1).opacity(0.35).frame(maxWidth: .infinity).padding(.bottom, 4)
    }
}

/// Almanac: the day (Gregorian and Hijri), the coming prayer and its time,
/// and the countdown.
struct PrayerAccessoryAlmanacView: View {
    let entry: PrayerWidgetEntry

    var body: some View {
        let format = entry.format
        let day = format.day(entry.date)
        HStack(spacing: 10) {
            VStack(spacing: 0) {
                Text(day["weekdayShort"] ?? "").font(.system(size: 10, weight: .bold)).opacity(0.8)
                Text(day["day"] ?? "").font(.system(size: 24, weight: .semibold))
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.trailing, 2)
            Rectangle().frame(width: 1).opacity(0.35).padding(.vertical, 6)
            VStack(alignment: .leading, spacing: 0) {
                // One Text, not an HStack: split across two views, the
                // name was offered only part of the width and truncated
                // ("Magh…"); as one run the whole line scales together.
                nameAndTime(format)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                accessoryCountdown(entry, size: 15, weight: .medium).opacity(0.9)
                Text(day["hijriShort"] ?? "").font(.system(size: 10.5)).opacity(0.7).lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .environment(\.layoutDirection, entry.rtl ? .rightToLeft : .leftToRight)
    }

    private func nameAndTime(_ format: PrayerWidgetFormat) -> Text {
        let name = Text(entry.targetName).font(.system(size: 15, weight: .bold))
        guard let date = entry.displayedPrayerDate else { return name }
        return name + Text(" ").font(.system(size: 13)) + accessoryTime(format, date, size: 13, weight: .medium)
    }
}

/// Inline: one line beside the clock.
struct PrayerAccessoryInlineView: View {
    let entry: PrayerWidgetEntry

    var body: some View {
        line.environment(\.locale, entry.format.timerLocale)
    }

    private var line: Text {
        let format = entry.format
        var line = Text("✿ \(entry.targetName)")
        if let date = entry.displayedPrayerDate {
            line = line + Text(" \(format.time(date))")
        }
        if let timer = PrayerCountdownText.text(entry) {
            line = line + Text(" · ") + timer
        }
        return line
    }
}

/// Before a location is set.
struct PrayerWidgetEmptyView: View {
    let entry: PrayerWidgetEntry
    let family: WidgetFamily

    var body: some View {
        let format = entry.format
        switch family {
        case .accessoryInline:
            Text("✿ \(format.string("setTitle"))")
        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                PrayerRoseMark(size: 26, bloom: 0.4)
            }
        default:
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    PrayerRoseMark(size: 9, bloom: 0.4)
                    Text(format.string("setTitle")).font(.system(size: 14, weight: .bold))
                }
                Text(format.string("setBody")).font(.system(size: 12)).opacity(0.8)
            }
            .lineLimit(2)
            .minimumScaleFactor(0.7)
            .frame(maxWidth: .infinity, alignment: .leading)
            .environment(\.layoutDirection, format.isRTL ? .rightToLeft : .leftToRight)
        }
    }
}
