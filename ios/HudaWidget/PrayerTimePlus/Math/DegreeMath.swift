import Foundation

@inline(__always)
func degreesToRadians(_ x: Double) -> Double {
    x * .pi / 180.0
}

@inline(__always)
func radiansToDegrees(_ x: Double) -> Double {
    x * 180.0 / .pi
}

@inline(__always)
func sinDeg(_ x: Double) -> Double {
    sin(degreesToRadians(x))
}

@inline(__always)
func cosDeg(_ x: Double) -> Double {
    cos(degreesToRadians(x))
}

@inline(__always)
func tanDeg(_ x: Double) -> Double {
    tan(degreesToRadians(x))
}

@inline(__always)
func arcsinDeg(_ x: Double) -> Double {
    radiansToDegrees(asin(x))
}

@inline(__always)
func arccosDeg(_ x: Double) -> Double {
    radiansToDegrees(acos(x))
}

@inline(__always)
func arccotDeg(_ x: Double) -> Double {
    radiansToDegrees(atan2(1.0, x))
}

@inline(__always)
func arctan2Deg(_ y: Double, _ x: Double) -> Double {
    radiansToDegrees(atan2(y, x))
}

func fixAngle(_ x: Double) -> Double {
    let wrapped = x - 360.0 * floor(x / 360.0)
    return wrapped < 0 ? wrapped + 360.0 : wrapped
}

func fixHour(_ x: Double) -> Double {
    let wrapped = x - 24.0 * floor(x / 24.0)
    return wrapped < 0 ? wrapped + 24.0 : wrapped
}
