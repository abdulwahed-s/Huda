import Foundation

public struct Coordinates: Sendable, Equatable {
    public let latitude: Double

    public let longitude: Double

    public let altitude: Double

    public init(
        latitude: Double,
        longitude: Double,
        altitude: Double = 0,
        validate: Bool = false,
    ) {
        if validate {
            precondition((-90.0 ... 90.0).contains(latitude), "latitude must be within -90...90")
            precondition(
                (-180.0 ... 180.0).contains(longitude),
                "longitude must be within -180...180",
            )
        }
        self.latitude = latitude
        self.longitude = longitude
        self.altitude = altitude
    }
}
