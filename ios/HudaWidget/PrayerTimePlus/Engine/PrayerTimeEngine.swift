import Foundation

struct DayTimes {
    let fajr: Int?
    let sunrise: Int?
    let dhuhr: Int?
    let asr: Int?
    let sunset: Int?
    let maghrib: Int?
    let isha: Int?

    var isBroken: Bool {
        let fajrBroken = fajr == nil || fajr == 0
        let ishaBroken: Bool
        if let isha {
            let hour = isha / 60
            ishaBroken = hour == 0 || hour == 12
        } else {
            ishaBroken = true
        }
        return fajrBroken || ishaBroken
    }
}

struct PrayerTimeEngine {
    let coordinates: Coordinates
    let year: Int
    let month: Int
    let day: Int
    let parameters: CalculationParameters
    let utcOffsetHours: Double
    let countryCode: String

    private static let elevationMethods: Set<String> = [
        "iraq", "morocco", "tunisia", "jordan", "orleans", "sudan", "belgium", "kazakhstan",
    ]

    private static let elevationCountries: Set<String> = ["PS", "IL", "CZ", "CH"]

    func compute() -> DayTimes {
        let latitude = coordinates.latitude
        let longitude = coordinates.longitude
        let base = SolarTime.julianDay(year: year, month: month, day: day) - longitude / 360.0
        let solar = SolarTime(baseJulianDay: base, latitude: latitude)

        let methodKey = parameters.method ?? ""
        let usesElevation = Self.elevationMethods.contains(methodKey)
            || Self.elevationCountries.contains(countryCode.uppercased())
        var dip = 0.833
        if usesElevation {
            dip += 0.0347 * coordinates.altitude.squareRoot()
        }

        var fajr = solar.sunAngleTime(angle: 180.0 - parameters.fajrAngle, t: 5.0 / 24.0)
        var sunrise = solar.sunAngleTime(angle: 180.0 - dip, t: 6.0 / 24.0)
        var dhuhr = solar.midDay(12.0 / 24.0)
        var asr = solar.asrTime(factor: Double(parameters.madhab.shadowFactor), t: 13.0 / 24.0)
        var sunset = solar.sunAngleTime(angle: dip, t: 18.0 / 24.0)
        var angleMaghrib = solar.sunAngleTime(angle: parameters.maghribValue, t: 18.0 / 24.0)
        var isha = solar.sunAngleTime(angle: parameters.ishaValue, t: 18.0 / 24.0)

        let localShift = utcOffsetHours - longitude / 15.0
        fajr += localShift
        sunrise += localShift
        dhuhr += localShift
        asr += localShift
        sunset += localShift
        angleMaghrib += localShift
        isha += localShift

        let method = parameters.methodAdjustments
        let manual = parameters.adjustments
        let fajrOffset = method.fajr + manual.fajr
        let sunriseOffset = method.sunrise + manual.sunrise
        let dhuhrOffset = method.dhuhr + manual.dhuhr
        let asrOffset = method.asr + manual.asr
        let maghribOffset = method.maghrib + manual.maghrib
        let ishaOffset = method.isha + manual.isha

        fajr += Double(fajrOffset) / 60.0
        sunrise += Double(sunriseOffset) / 60.0
        dhuhr += Double(dhuhrOffset) / 60.0
        asr += Double(asrOffset) / 60.0

        let sunsetBasedMaghrib = sunset + Double(maghribOffset) / 60.0
        angleMaghrib += Double(maghribOffset) / 60.0
        let angleIsha = isha + Double(ishaOffset) / 60.0
        let maghrib: Double = if parameters.maghribIsInterval {
            sunsetBasedMaghrib + parameters.maghribValue / 60.0
        } else if parameters.maghribValue > 0,
                  angleMaghrib.isFinite,
                  angleMaghrib > sunset,
                  parameters.ishaIsInterval || !angleIsha.isFinite || angleMaghrib < angleIsha
        {
            angleMaghrib
        } else {
            sunsetBasedMaghrib
        }

        if parameters.ishaIsInterval {
            isha = maghrib + parameters.ishaValue / 60.0 + Double(ishaOffset) / 60.0
        } else {
            isha = angleIsha
        }

        if methodKey == "makkah", countryCode.uppercased() == "SA", parameters.isRamadan {
            isha += 0.5
        }

        if let rule = activeHighLatitudeRule {
            let night = fixHour(sunrise - sunset)
            let fajrPortion = Self.nightPortion(angle: parameters.fajrAngle, rule: rule) * night
            if fajr.isNaN || fixHour(sunrise - fajr) > fajrPortion {
                fajr = sunrise - fajrPortion + Double(fajrOffset) / 60.0
            }
            let ishaAngle = parameters.ishaIsInterval ? 18.0 : parameters.ishaValue
            let ishaPortion = Self.nightPortion(angle: ishaAngle, rule: rule) * night
            if isha.isNaN || fixHour(isha - maghrib) > ishaPortion {
                isha = maghrib + ishaPortion + Double(ishaOffset) / 60.0
            }
        }

        return DayTimes(
            fajr: Self.roundedMinute(fajr),
            sunrise: Self.roundedMinute(sunrise),
            dhuhr: Self.roundedMinute(dhuhr),
            asr: Self.roundedMinute(asr),
            sunset: Self.roundedMinute(sunset),
            maghrib: Self.roundedMinute(maghrib),
            isha: Self.roundedMinute(isha)
        )
    }

    private var activeHighLatitudeRule: HighLatitudeRule? {
        switch parameters.highLatitudeRule {
        case .middleOfTheNight, .seventhOfTheNight, .twilightAngle:
            parameters.highLatitudeRule
        case .automatic, .unadjusted:
            nil
        }
    }

    private static func nightPortion(angle: Double, rule: HighLatitudeRule) -> Double {
        switch rule {
        case .twilightAngle:
            angle / 60.0
        case .middleOfTheNight:
            0.5
        case .seventhOfTheNight:
            0.14286
        case .automatic, .unadjusted:
            0.0
        }
    }

    private static func roundedMinute(_ hours: Double) -> Int? {
        guard !hours.isNaN else { return nil }
        let bumped = fixHour(hours + 0.0083333333)
        let hour = floor(bumped)
        let minute = floor((bumped - hour) * 60.0)
        return Int(hour) * 60 + Int(minute)
    }
}
