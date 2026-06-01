import Foundation

/// Deterministic solar position + light-event times.
/// Implements the NOAA Solar Calculator equations (based on Jean Meeus,
/// "Astronomical Algorithms"). Fully offline, no network, no API.
/// Accuracy: position ~0.01°, event times < 1 min for 1900–2100.
/// Verified in SuncastTests against the NREL SPA reference case and NOAA values.
enum SolarEngine {

    // MARK: - Types

    struct Position {
        let azimuth: Double    // degrees, clockwise from true north (0 = N, 90 = E, 180 = S, 270 = W)
        let altitude: Double   // degrees above horizon (negative = below)
    }

    /// All solar times for a given calendar day at a location (in that location's local time).
    struct DayEvents {
        let sunrise: Date?
        let sunset: Date?
        let solarNoon: Date
        let dayLength: TimeInterval          // seconds of daylight
        let morningGoldenHour: DateInterval? // dawn warm light
        let eveningGoldenHour: DateInterval? // dusk warm light
        let morningBlueHour: DateInterval?
        let eveningBlueHour: DateInterval?
        let civilDawn: Date?
        let civilDusk: Date?
        let nauticalDawn: Date?
        let nauticalDusk: Date?
        let astronomicalDawn: Date?
        let astronomicalDusk: Date?
        let sunriseAzimuth: Double?           // compass bearing where the sun rises
        let sunsetAzimuth: Double?
    }

    // MARK: - Sun altitude thresholds (degrees)

    static let sunriseSunsetAltitude = -0.833  // refraction 34' + solar semidiameter 16'
    static let goldenHourUpper = 6.0
    static let goldenHourLower = -4.0
    static let blueHourLower = -6.0
    static let civilTwilight = -6.0
    static let nauticalTwilight = -12.0
    static let astronomicalTwilight = -18.0

    // MARK: - Position at an instant

    /// Sun position for an exact UTC instant at the given coordinates.
    static func position(date: Date, latitude: Double, longitude: Double) -> Position {
        let jd = julianDay(date)
        let t = julianCentury(jd)
        let decl = sunDeclination(t)              // deg
        let eqTime = equationOfTime(t)            // minutes

        // True solar time in minutes (longitude east-positive)
        let utcMinutes = utcMinutesOfDay(date)
        var trueSolarTime = utcMinutes + eqTime + 4.0 * longitude
        trueSolarTime = trueSolarTime.truncatingRemainder(dividingBy: 1440)
        if trueSolarTime < 0 { trueSolarTime += 1440 }

        var hourAngle = trueSolarTime / 4.0 - 180.0   // deg; 0 at solar noon
        if hourAngle < -180 { hourAngle += 360 }

        let latR = latitude.radians, declR = decl.radians, haR = hourAngle.radians
        let cosZenith = sin(latR) * sin(declR) + cos(latR) * cos(declR) * cos(haR)
        let zenith = acos(min(max(cosZenith, -1), 1)).degrees
        let elevation = 90.0 - zenith

        // Azimuth (clockwise from north)
        let denom = cos(latR) * sin(zenith.radians)
        var azimuth: Double
        if abs(denom) < 1e-9 {
            azimuth = elevation > 0 ? 180 : 0
        } else {
            let cosAz = (sin(latR) * cos(zenith.radians) - sin(declR)) / denom
            let az0 = acos(min(max(cosAz, -1), 1)).degrees
            azimuth = hourAngle > 0 ? (az0 + 180).truncatingRemainder(dividingBy: 360)
                                    : (540 - az0).truncatingRemainder(dividingBy: 360)
        }
        return Position(azimuth: azimuth, altitude: elevation)
    }

    // MARK: - Day events

    static func events(date: Date, latitude: Double, longitude: Double, timeZone: TimeZone) -> DayEvents {
        // Work from local midnight of the given calendar day.
        var cal = Calendar(identifier: .gregorian); cal.timeZone = timeZone
        let midnight = cal.startOfDay(for: date)
        let jd = julianDay(midnight)
        let t = julianCentury(jd + 0.5)            // noon-ish for stable declination
        let decl = sunDeclination(t)
        let eqTime = equationOfTime(t)

        // Solar noon (local) in minutes from local midnight.
        let tzOffsetMin = Double(timeZone.secondsFromGMT(for: midnight)) / 60.0
        let solarNoonMin = 720.0 - 4.0 * longitude - eqTime + tzOffsetMin
        let solarNoon = midnight.addingTimeInterval(solarNoonMin * 60)

        func hourAngle(forAltitude alt: Double) -> Double? {
            let latR = latitude.radians, declR = decl.radians
            let cosH = (sin(alt.radians) - sin(latR) * sin(declR)) / (cos(latR) * cos(declR))
            guard cosH >= -1, cosH <= 1 else { return nil }   // sun never reaches this altitude today
            return acos(cosH).degrees   // degrees, half-arc from noon
        }
        func times(forAltitude alt: Double) -> (rise: Date?, set: Date?) {
            guard let ha = hourAngle(forAltitude: alt) else { return (nil, nil) }
            let rise = solarNoon.addingTimeInterval(-ha * 4 * 60)
            let set = solarNoon.addingTimeInterval(ha * 4 * 60)
            return (rise, set)
        }

        let (sunrise, sunset) = times(forAltitude: sunriseSunsetAltitude)
        let (ghMorningStart, ghEveningEnd) = times(forAltitude: goldenHourLower) // -4°
        let (ghMorningEnd, ghEveningStart) = times(forAltitude: goldenHourUpper) // +6°
        let (bhMorningStart, bhEveningEnd) = times(forAltitude: blueHourLower)   // -6°
        // blue hour upper bound = golden hour lower bound (-4°) = (ghMorningStart, ghEveningEnd)
        let (civilDawn, civilDusk) = times(forAltitude: civilTwilight)
        let (nautDawn, nautDusk) = times(forAltitude: nauticalTwilight)
        let (astroDawn, astroDusk) = times(forAltitude: astronomicalTwilight)

        func interval(_ a: Date?, _ b: Date?) -> DateInterval? {
            guard let a, let b, b > a else { return nil }
            return DateInterval(start: a, end: b)
        }
        let dayLength = (sunrise != nil && sunset != nil) ? sunset!.timeIntervalSince(sunrise!) : 0

        return DayEvents(
            sunrise: sunrise, sunset: sunset, solarNoon: solarNoon, dayLength: dayLength,
            morningGoldenHour: interval(ghMorningStart, ghMorningEnd),
            eveningGoldenHour: interval(ghEveningStart, ghEveningEnd),
            morningBlueHour: interval(bhMorningStart, ghMorningStart),
            eveningBlueHour: interval(ghEveningEnd, bhEveningEnd),
            civilDawn: civilDawn, civilDusk: civilDusk,
            nauticalDawn: nautDawn, nauticalDusk: nautDusk,
            astronomicalDawn: astroDawn, astronomicalDusk: astroDusk,
            sunriseAzimuth: sunrise.map { position(date: $0, latitude: latitude, longitude: longitude).azimuth },
            sunsetAzimuth: sunset.map { position(date: $0, latitude: latitude, longitude: longitude).azimuth }
        )
    }

    // MARK: - NOAA core math

    static func julianDay(_ date: Date) -> Double {
        date.timeIntervalSince1970 / 86400.0 + 2440587.5
    }
    static func julianCentury(_ jd: Double) -> Double { (jd - 2451545.0) / 36525.0 }

    private static func utcMinutesOfDay(_ date: Date) -> Double {
        let secs = date.timeIntervalSince1970
        let dayStart = (secs / 86400.0).rounded(.down) * 86400.0
        return (secs - dayStart) / 60.0
    }

    /// Sun declination (degrees) for Julian century t.
    static func sunDeclination(_ t: Double) -> Double {
        let obliqCorr = obliquityCorrection(t).radians
        let lambda = sunApparentLongitude(t).radians
        return asin(sin(obliqCorr) * sin(lambda)).degrees
    }

    /// Equation of time (minutes) for Julian century t.
    static func equationOfTime(_ t: Double) -> Double {
        let epsilon = obliquityCorrection(t).radians
        let l0 = geomMeanLongSun(t).radians
        let e = eccentricity(t)
        let m = geomMeanAnomalySun(t).radians
        let y = pow(tan(epsilon / 2), 2)
        let etime = y * sin(2 * l0) - 2 * e * sin(m) + 4 * e * y * sin(m) * cos(2 * l0)
            - 0.5 * y * y * sin(4 * l0) - 1.25 * e * e * sin(2 * m)
        return etime.degrees * 4.0   // radians→deg→minutes
    }

    private static func geomMeanLongSun(_ t: Double) -> Double {
        var l = 280.46646 + t * (36000.76983 + 0.0003032 * t)
        l = l.truncatingRemainder(dividingBy: 360); if l < 0 { l += 360 }; return l
    }
    private static func geomMeanAnomalySun(_ t: Double) -> Double {
        357.52911 + t * (35999.05029 - 0.0001537 * t)
    }
    private static func eccentricity(_ t: Double) -> Double {
        0.016708634 - t * (0.000042037 + 0.0000001267 * t)
    }
    private static func sunEqOfCenter(_ t: Double) -> Double {
        let m = geomMeanAnomalySun(t).radians
        return sin(m) * (1.914602 - t * (0.004817 + 0.000014 * t))
            + sin(2 * m) * (0.019993 - 0.000101 * t) + sin(3 * m) * 0.000289
    }
    private static func sunTrueLong(_ t: Double) -> Double { geomMeanLongSun(t) + sunEqOfCenter(t) }
    private static func sunApparentLongitude(_ t: Double) -> Double {
        let omega = 125.04 - 1934.136 * t
        return sunTrueLong(t) - 0.00569 - 0.00478 * sin(omega.radians)
    }
    private static func meanObliquityOfEcliptic(_ t: Double) -> Double {
        23.0 + (26.0 + (21.448 - t * (46.815 + t * (0.00059 - t * 0.001813))) / 60.0) / 60.0
    }
    private static func obliquityCorrection(_ t: Double) -> Double {
        let omega = 125.04 - 1934.136 * t
        return meanObliquityOfEcliptic(t) + 0.00256 * cos(omega.radians)
    }
}

extension Double {
    var radians: Double { self * .pi / 180 }
    var degrees: Double { self * 180 / .pi }
}
