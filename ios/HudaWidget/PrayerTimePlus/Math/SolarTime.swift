import Foundation

struct SolarTime {
    let baseJulianDay: Double

    let latitude: Double

    static func julianDay(year: Int, month: Int, day: Int) -> Double {
        var y = year
        var m = month
        if m <= 2 {
            y -= 1
            m += 12
        }
        let a = floor(Double(y) / 100.0)
        return floor((Double(y) + 4716.0) * 365.25)
            + floor((Double(m) + 1.0) * 30.6001)
            + Double(day)
            + (2.0 - a + floor(a / 4.0))
            - 1524.5
    }

    static func sunPosition(_ julianDay: Double) -> (declination: Double, equationOfTime: Double) {
        let daysSinceEpoch = julianDay - 2451545.0
        let meanAnomaly = fixAngle(0.98560028 * daysSinceEpoch + 357.529)
        let meanLongitude = fixAngle(0.98564736 * daysSinceEpoch + 280.459)
        let eclipticLongitude = fixAngle(
            meanLongitude + 1.915 * sinDeg(meanAnomaly) + 0.020 * sinDeg(2.0 * meanAnomaly),
        )
        let obliquity = 23.439 - 3.6e-7 * daysSinceEpoch

        let declination = arcsinDeg(sinDeg(obliquity) * sinDeg(eclipticLongitude))
        let rightAscension = arctan2Deg(
            cosDeg(obliquity) * sinDeg(eclipticLongitude),
            cosDeg(eclipticLongitude),
        ) / 15.0
        let equationOfTime = meanLongitude / 15.0 - fixHour(rightAscension)
        return (declination, equationOfTime)
    }

    func midDay(_ dayFraction: Double) -> Double {
        let equationOfTime = Self.sunPosition(baseJulianDay + dayFraction).equationOfTime
        return fixHour(12.0 - equationOfTime)
    }

    func sunAngleTime(angle: Double, t dayFraction: Double) -> Double {
        let declination = Self.sunPosition(baseJulianDay + dayFraction).declination
        let noon = midDay(dayFraction)
        let numerator = -sinDeg(angle) - sinDeg(declination) * sinDeg(latitude)
        let denominator = cosDeg(declination) * cosDeg(latitude)
        var hourAngle = arccosDeg(numerator / denominator) / 15.0
        if angle > 90.0 {
            hourAngle = -hourAngle
        }
        return noon + hourAngle
    }

    func asrTime(factor: Double, t dayFraction: Double) -> Double {
        let declination = Self.sunPosition(baseJulianDay + dayFraction).declination
        let altitude = arccotDeg(factor + tanDeg(abs(latitude - declination)))
        return sunAngleTime(angle: -altitude, t: dayFraction)
    }
}
