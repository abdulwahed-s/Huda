public enum HighLatitudeRule: Sendable, Equatable, CaseIterable {
    case automatic

    case unadjusted

    case middleOfTheNight

    case seventhOfTheNight

    case twilightAngle
}
