import Foundation

public struct SunnahTimes: Sendable {
    public let middleOfTheNight: Date?

    public let lastThirdOfTheNight: Date?

    public init(from prayerTimes: PrayerTimes) {
        guard let maghrib = prayerTimes.maghrib,
              let nextFajr = prayerTimes.dayAfter().fajr
        else {
            middleOfTheNight = nil
            lastThirdOfTheNight = nil
            return
        }
        let night = nextFajr.timeIntervalSince(maghrib)
        middleOfTheNight = Self.roundedToMinute(maghrib.addingTimeInterval(night / 2.0))
        lastThirdOfTheNight = Self.roundedToMinute(maghrib.addingTimeInterval(night * 2.0 / 3.0))
    }

    private static func roundedToMinute(_ date: Date) -> Date {
        Date(timeIntervalSince1970: (date.timeIntervalSince1970 / 60.0).rounded() * 60.0)
    }
}
