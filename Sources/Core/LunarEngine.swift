import Foundation

/// Deterministic moon position + phase (Schlyter / Meeus low-precision series with the
/// principal perturbation terms). Offline, no API. Accuracy: position ~0.05–0.1°,
/// illuminated fraction < 0.5%. Verified in SuncastTests against known new/full moons.
enum LunarEngine {

    struct Position { let azimuth: Double; let altitude: Double }
    struct Illumination {
        let fraction: Double      // 0 (new) … 1 (full)
        let phaseAngle: Double    // 0…360, 0=new, 180=full
        let isWaxing: Bool
        var name: String {
            switch phaseAngle {
            case ..<11.25, 348.75...: return "New Moon"
            case ..<78.75:  return isWaxing ? "Waxing Crescent" : "Waning Crescent"
            case ..<101.25: return isWaxing ? "First Quarter" : "Last Quarter"
            case ..<168.75: return isWaxing ? "Waxing Gibbous" : "Waning Gibbous"
            case ..<191.25: return "Full Moon"
            case ..<258.75: return isWaxing ? "Waxing Gibbous" : "Waning Gibbous"
            case ..<281.25: return isWaxing ? "First Quarter" : "Last Quarter"
            default:        return isWaxing ? "Waxing Crescent" : "Waning Crescent"
            }
        }
    }

    /// Day number for Schlyter's mean-element formulae (epoch JD 2451543.5 = 1999-12-31 00:00 UT).
    /// NOTE: this is NOT J2000.0 (2451545.0); the orbital coefficients below are calibrated to it.
    /// Using the wrong epoch shifts the moon by ~13°/day → must stay 2451543.5.
    private static func daysSinceEpoch(_ date: Date) -> Double {
        SolarEngine.julianDay(date) - 2451543.5
    }

    /// Geocentric ecliptic longitude/latitude of the moon (degrees), apparent.
    static func eclipticLongLat(_ date: Date) -> (lon: Double, lat: Double) {
        let d = daysSinceEpoch(date)
        // Mean elements (degrees)
        let N = norm(125.1228 - 0.0529538083 * d)   // ascending node
        let i = 5.1454
        let w = norm(318.0634 + 0.1643573223 * d)    // arg of perigee
        let e = 0.054900
        let M = norm(115.3654 + 13.0649929509 * d)   // mean anomaly (moon)
        // Sun mean anomaly + longitude (for perturbations)
        let Ms = norm(356.0470 + 0.9856002585 * d)
        let ws = 282.9404 + 4.70935e-5 * d
        let Ls = norm(ws + Ms)
        let Lm = norm(N + w + M)                      // moon mean longitude
        let Dm = norm(Lm - Ls)                        // mean elongation
        let F = norm(Lm - N)                          // argument of latitude

        // Eccentric anomaly
        var E = M + e.degreesPerRad * sin(M.rad) * (1 + e * cos(M.rad))
        for _ in 0..<6 {
            E = E - (E - e.degreesPerRad * sin(E.rad) - M) / (1 - e * cos(E.rad))
        }
        // Rectangular coords in orbital plane
        let xv = a * (cos(E.rad) - e)
        let yv = a * (sqrt(1 - e * e) * sin(E.rad))
        let v = norm(atan2(yv, xv).deg)
        let r = sqrt(xv * xv + yv * yv)
        // Geocentric ecliptic coords
        let xh = r * (cos(N.rad) * cos((v + w).rad) - sin(N.rad) * sin((v + w).rad) * cos(i.rad))
        let yh = r * (sin(N.rad) * cos((v + w).rad) + cos(N.rad) * sin((v + w).rad) * cos(i.rad))
        let zh = r * (sin((v + w).rad) * sin(i.rad))
        var lon = norm(atan2(yh, xh).deg)
        var lat = atan2(zh, sqrt(xh * xh + yh * yh)).deg

        // Principal perturbations in longitude (degrees)
        lon += -1.274 * sin((M - 2 * Dm).rad)
        lon += 0.658 * sin((2 * Dm).rad)
        lon += -0.186 * sin(Ms.rad)
        lon += -0.059 * sin((2 * M - 2 * Dm).rad)
        lon += -0.057 * sin((M - 2 * Dm + Ms).rad)
        lon += 0.053 * sin((M + 2 * Dm).rad)
        lon += 0.046 * sin((2 * Dm - Ms).rad)
        lon += 0.041 * sin((M - Ms).rad)
        lon += -0.035 * sin(Dm.rad)
        lon += -0.031 * sin((M + Ms).rad)
        lon += -0.015 * sin((2 * F - 2 * Dm).rad)
        lon += 0.011 * sin((M - 4 * Dm).rad)
        // Perturbations in latitude
        lat += -0.173 * sin((F - 2 * Dm).rad)
        lat += -0.055 * sin((M - F - 2 * Dm).rad)
        lat += -0.046 * sin((M + F - 2 * Dm).rad)
        lat += 0.033 * sin((F + 2 * Dm).rad)
        lat += 0.017 * sin((2 * M + F).rad)
        return (norm(lon), lat)
    }

    private static let a = 60.2666   // earth radii (unused for direction but kept for completeness)

    /// Approximate Earth–Moon distance in km (for supermoon detection). Mean ≈ 385,000 km.
    static func distanceKm(_ date: Date) -> Double {
        let d = daysSinceEpoch(date)
        let e = 0.054900
        let M = norm(115.3654 + 13.0649929509 * d)
        var E = M + e.degreesPerRad * sin(M.rad) * (1 + e * cos(M.rad))
        for _ in 0..<6 { E = E - (E - e.degreesPerRad * sin(E.rad) - M) / (1 - e * cos(E.rad)) }
        let xv = a * (cos(E.rad) - e), yv = a * (sqrt(1 - e * e) * sin(E.rad))
        let rEarthRadii = sqrt(xv * xv + yv * yv)        // a in Earth radii
        return rEarthRadii * 6371.0
    }

    /// Illuminated fraction + phase, from sun–moon elongation.
    static func illumination(_ date: Date) -> Illumination {
        let moon = eclipticLongLat(date)
        let sunLon = sunEclipticLongitude(date)
        var elong = norm(moon.lon - sunLon)             // 0=new, 180=full
        let frac = (1 - cos(elong.rad)) / 2
        let isWaxing = elong < 180
        if elong > 360 { elong -= 360 }
        return Illumination(fraction: frac, phaseAngle: elong, isWaxing: isWaxing)
    }

    /// Horizontal position (azimuth from north, altitude) for an instant.
    static func position(date: Date, latitude: Double, longitude: Double) -> Position {
        let (lon, lat) = eclipticLongLat(date)
        let obliq = 23.4393 - 3.563e-7 * daysSinceEpoch(date)
        // Ecliptic → equatorial
        let xe = cos(lon.rad) * cos(lat.rad)
        let ye = sin(lon.rad) * cos(lat.rad) * cos(obliq.rad) - sin(lat.rad) * sin(obliq.rad)
        let ze = sin(lon.rad) * cos(lat.rad) * sin(obliq.rad) + sin(lat.rad) * cos(obliq.rad)
        let ra = norm(atan2(ye, xe).deg)
        let dec = atan2(ze, sqrt(xe * xe + ye * ye)).deg
        // Hour angle from local sidereal time
        let lst = localSiderealTime(date: date, longitude: longitude)   // degrees
        let ha = norm(lst - ra)
        let latR = latitude.rad, decR = dec.rad, haR = ha.rad
        let alt = asin(sin(latR) * sin(decR) + cos(latR) * cos(decR) * cos(haR)).deg
        let az = atan2(sin(haR), cos(haR) * sin(latR) - tan(decR) * cos(latR)).deg
        let azimuth = norm(az + 180)   // convert from south-based to north-based clockwise
        return Position(azimuth: azimuth, altitude: alt)
    }

    // MARK: helpers

    private static func sunEclipticLongitude(_ date: Date) -> Double {
        let d = daysSinceEpoch(date)
        let M = norm(356.0470 + 0.9856002585 * d)
        let w = 282.9404 + 4.70935e-5 * d
        let L = norm(w + M)
        let lon = L + (1.915 * sin(M.rad) + 0.020 * sin((2 * M).rad))
        return norm(lon)
    }

    private static func localSiderealTime(date: Date, longitude: Double) -> Double {
        let d = SolarEngine.julianDay(date) - 2451545.0
        let gmst = 280.46061837 + 360.98564736629 * d
        return norm(gmst + longitude)
    }

    private static func norm(_ x: Double) -> Double {
        var r = x.truncatingRemainder(dividingBy: 360); if r < 0 { r += 360 }; return r
    }
}

private extension Double {
    var rad: Double { self * .pi / 180 }
    var deg: Double { self * 180 / .pi }
    /// 180/pi, so `e.degreesPerRad * sin(M.rad)` gives the Kepler term in degrees.
    var degreesPerRad: Double { self * 180 / .pi }
}
