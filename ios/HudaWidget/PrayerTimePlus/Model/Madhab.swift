public enum Madhab: Int, Sendable, Equatable, CaseIterable {
    case shafi = 0

    case hanafi = 1

    public var shadowFactor: Int {
        rawValue + 1
    }
}
