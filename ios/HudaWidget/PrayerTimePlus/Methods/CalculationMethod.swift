public enum CalculationMethod: String, Sendable, Equatable, CaseIterable {
    case muslimWorldLeague = "mwl"
    case egyptian = "egypt"
    case ummAlQura = "makkah"
    case northAmerica = "isna"
    case karachi

    case emirates
    case dubai
    case qatar
    case kuwait
    case oman
    case turkey
    case morocco
    case algeria
    case tunisia
    case sudan
    case libya
    case syria
    case jordan
    case iraq
    case palestine
    case kazakhstan
    case tajikistan
    case maldives
    case moscow
    case malaysia
    case malaysia2
    case indonesia
    case southKorea = "southkorea"
    case omanMuscat
    case azrou

    case london
    case birmingham
    case blackburn
    case aachen
    case munchen
    case potsdam
    case nurnberg
    case austria
    case belgium
    case luxembourg
    case czech
    case switzerland
    case fribourg
    case uoif
    case paris
    case toulouse
    case lyon
    case orleans
    case montreal
    case windsor
    case calgary
    case mississauga
    case rotterdam
    case dordrecht
    case eindhoven

    case other

    public var key: String {
        self == .other ? "custom" : rawValue
    }

    public var parameters: CalculationParameters {
        let columns = GeneratedMethodData.parameters[key]
            ?? GeneratedMethodData.parameters["mwl"]
            ?? [18, 1, 0, 0, 17, 0, 0, 0, 0, 0, 0]
        return CalculationParameters(key: key, columns: columns)
    }

    public static func from(key: String) -> CalculationMethod? {
        if key == "custom" || key == "other" {
            return .other
        }
        return CalculationMethod(rawValue: key)
    }
}
