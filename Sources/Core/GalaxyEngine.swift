import Foundation

/// Milky Way galactic-core planning. The galactic center is a fixed point on the sky
/// (Sagittarius A*): RA 17h45.6m (266.405°), Dec −28.936°. We compute its horizontal
/// position the same way as a star, and a nightly visibility window (core up + the sky
/// astronomically dark + the moon down/dim). Fully offline. Verified in tests via the
/// independent transit-altitude identity (alt_transit = 90 − |lat − dec|).
enum GalaxyEngine {
    static let coreRA = 266.405      // degrees
    static let coreDec = -28.936     // degrees

    struct Position { let azimuth: Double; let altitude: Double }

    static func position(date: Date, latitude: Double, longitude: Double) -> Position {
        let d = SolarEngine.julianDay(date) - 2451545.0
        let gmst = norm(280.46061837 + 360.98564736629 * d)
        let lst = norm(gmst + longitude)
        let ha = norm(lst - coreRA)
        let latR = latitude * .pi/180, decR = coreDec * .pi/180, haR = ha * .pi/180
        let alt = asin(sin(latR)*sin(decR) + cos(latR)*cos(decR)*cos(haR)) * 180/Double.pi
        let az = atan2(sin(haR), cos(haR)*sin(latR) - tan(decR)*cos(latR)) * 180/Double.pi
        return Position(azimuth: norm(az + 180), altitude: alt)
    }

    /// Rise / transit / set of the core across the local day.
    struct Night { let rise: Date?; let transit: Date?; let set: Date?; let maxAltitude: Double }
    static func night(date: Date, latitude: Double, longitude: Double, timeZone: TimeZone) -> Night {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = timeZone
        let start = cal.startOfDay(for: date)
        var prev = position(date: start, latitude: latitude, longitude: longitude).altitude
        var rise: Date?, set: Date?, transit: Date?, maxAlt = prev
        for i in 1...288 {                                   // every 5 min
            let t = start.addingTimeInterval(Double(i)*300)
            let alt = position(date: t, latitude: latitude, longitude: longitude).altitude
            if prev < 0, alt >= 0, rise == nil { rise = t }
            if prev >= 0, alt < 0, set == nil { set = t }
            if alt > maxAlt { maxAlt = alt; transit = t }
            prev = alt
        }
        return Night(rise: rise, transit: transit, set: set, maxAltitude: maxAlt)
    }

    /// Best Milky Way shooting window tonight: core above horizon AND sun below −18°
    /// (astronomical darkness) AND moon below horizon or dim.
    static func visibilityWindow(date: Date, latitude: Double, longitude: Double,
                                 timeZone: TimeZone) -> DateInterval? {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = timeZone
        // scan from local noon to next noon (covers the whole night)
        let noon = cal.startOfDay(for: date).addingTimeInterval(12*3600)
        var windowStart: Date?, best: DateInterval?
        for i in 0...288 {                                   // 24h, every 5 min
            let t = noon.addingTimeInterval(Double(i)*300)
            let core = position(date: t, latitude: latitude, longitude: longitude).altitude
            let sun = SolarEngine.position(date: t, latitude: latitude, longitude: longitude).altitude
            let moon = LunarEngine.position(date: t, latitude: latitude, longitude: longitude).altitude
            let moonLit = LunarEngine.illumination(t).fraction
            let visible = core > 0 && sun < -18 && (moon < 0 || moonLit < 0.4)
            if visible, windowStart == nil { windowStart = t }
            if !visible, let s = windowStart {
                let iv = DateInterval(start: s, end: t)
                if best == nil || iv.duration > best!.duration { best = iv }
                windowStart = nil
            }
        }
        if let s = windowStart { best = DateInterval(start: s, end: noon.addingTimeInterval(288*300)) }
        return best
    }

    private static func norm(_ x: Double) -> Double {
        var r = x.truncatingRemainder(dividingBy: 360); if r < 0 { r += 360 }; return r
    }
}
