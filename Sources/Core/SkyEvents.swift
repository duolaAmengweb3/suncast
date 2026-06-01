import Foundation

/// Upcoming sky events for notifications/planning: full/new moon, supermoon, solstice,
/// equinox, Milky Way season. All scanned from the verified engines (no fake calendar).
enum SkyEvents {
    struct Event { let kind: String; let title: String; let date: Date }

    /// Next moon-illumination extreme after `from`: peak (full) or trough (new).
    static func nextMoon(full: Bool, after from: Date) -> Date {
        // Coarse scan 1–45 days at 2h, then refine at 5 min.
        func best(_ start: Date, _ end: Date, _ step: Double) -> Date {
            var t = start, bd = start, bv = score(start)
            while t < end {
                let v = score(t); if v > bv { bv = v; bd = t }
                t = t.addingTimeInterval(step)
            }
            return bd
        }
        func score(_ d: Date) -> Double {
            let f = LunarEngine.illumination(d).fraction
            return full ? f : (1 - f)
        }
        let coarse = best(from.addingTimeInterval(3600), from.addingTimeInterval(45*86400), 2*3600)
        return best(coarse.addingTimeInterval(-3*3600), coarse.addingTimeInterval(3*3600), 300)
    }

    /// Is the next full moon a supermoon (near perigee)?
    static func isSupermoon(_ fullMoonDate: Date) -> Bool { LunarEngine.distanceKm(fullMoonDate) < 361_500 }

    /// Next solstice (|declination| max) or equinox (declination crosses 0) after `from`.
    static func nextSolsticeOrEquinox(after from: Date) -> Event {
        var t = from.addingTimeInterval(86400)
        let end = from.addingTimeInterval(400*86400)
        var prevDec = decl(from)
        var prevSlope = decl(from.addingTimeInterval(86400)) - prevDec
        while t < end {
            let dec = decl(t)
            let next = decl(t.addingTimeInterval(86400))
            let slope = next - dec
            if prevDec < 0, dec >= 0 { return Event(kind: "equinox", title: "March Equinox", date: refineZero(t)) }
            if prevDec > 0, dec <= 0 { return Event(kind: "equinox", title: "September Equinox", date: refineZero(t)) }
            if prevSlope > 0, slope <= 0 { return Event(kind: "solstice", title: "June Solstice", date: t) }
            if prevSlope < 0, slope >= 0 { return Event(kind: "solstice", title: "December Solstice", date: t) }
            prevDec = dec; prevSlope = slope; t = t.addingTimeInterval(86400)
        }
        return Event(kind: "solstice", title: "Solstice", date: t)
    }
    private static func decl(_ d: Date) -> Double { SolarEngine.sunDeclination(SolarEngine.julianCentury(SolarEngine.julianDay(d))) }
    private static func refineZero(_ around: Date) -> Date {
        var lo = around.addingTimeInterval(-86400), hi = around
        for _ in 0..<20 { let mid = lo.addingTimeInterval(hi.timeIntervalSince(lo)/2)
            if (decl(lo) < 0) == (decl(mid) < 0) { lo = mid } else { hi = mid } }
        return lo
    }

    /// Is the Milky Way core in season at this location (a visibility window exists tonight)?
    static func milkyWayInSeason(date: Date, latitude: Double, longitude: Double, timeZone: TimeZone) -> Bool {
        GalaxyEngine.visibilityWindow(date: date, latitude: latitude, longitude: longitude, timeZone: timeZone) != nil
    }
}
