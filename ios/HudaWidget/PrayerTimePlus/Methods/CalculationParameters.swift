public struct CalculationParameters: Sendable, Equatable {
    public var method: String?

    public var fajrAngle: Double

    public var maghribIsInterval: Bool

    public var maghribValue: Double

    public var ishaIsInterval: Bool

    public var ishaValue: Double

    public var methodAdjustments: PrayerAdjustments

    public var adjustments: PrayerAdjustments

    public var madhab: Madhab

    public var highLatitudeRule: HighLatitudeRule

    public var isRamadan: Bool

    public init(
        method: String? = nil,
        fajrAngle: Double = 0,
        maghribIsInterval: Bool = false,
        maghribValue: Double = 0,
        ishaIsInterval: Bool = false,
        ishaValue: Double = 0,
        methodAdjustments: PrayerAdjustments = PrayerAdjustments(),
        adjustments: PrayerAdjustments = PrayerAdjustments(),
        madhab: Madhab = .shafi,
        highLatitudeRule: HighLatitudeRule = .automatic,
        isRamadan: Bool = false
    ) {
        self.method = method
        self.fajrAngle = fajrAngle
        self.maghribIsInterval = maghribIsInterval
        self.maghribValue = maghribValue
        self.ishaIsInterval = ishaIsInterval
        self.ishaValue = ishaValue
        self.methodAdjustments = methodAdjustments
        self.adjustments = adjustments
        self.madhab = madhab
        self.highLatitudeRule = highLatitudeRule
        self.isRamadan = isRamadan
    }
}

extension CalculationParameters {
    init(key: String, columns: [Double]) {
        func value(_ index: Int) -> Double {
            index < columns.count ? columns[index] : 0
        }
        func offset(_ index: Int) -> Int {
            Int(value(index))
        }

        self.init(
            method: key,
            fajrAngle: value(0),
            maghribIsInterval: value(1) == 1,
            maghribValue: value(2),
            ishaIsInterval: value(3) == 1,
            ishaValue: value(4),
            methodAdjustments: PrayerAdjustments(
                fajr: offset(5),
                sunrise: offset(6),
                dhuhr: offset(7),
                asr: offset(8),
                maghrib: offset(9),
                isha: offset(10)
            )
        )
    }
}
