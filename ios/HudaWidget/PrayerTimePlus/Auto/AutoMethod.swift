public enum AutoMethod {
    public static func forCountry(_ iso2: String) -> CalculationMethod {
        let code = iso2.uppercased()
        let key = GeneratedAutoData.country[code] ?? GeneratedAutoData.mwlDefault
        return CalculationMethod.from(key: key) ?? .muslimWorldLeague
    }
}
