import XCTest
import StoreKitTest
@testable import Suncast

/// Ground-truth verification: the astronomy must match published references,
/// otherwise every number in the app is fake. No mocks — real computation.
final class SuncastTests: XCTestCase {

    private func utc(_ y: Int, _ mo: Int, _ d: Int, _ h: Int, _ mi: Int, _ s: Int = 0) -> Date {
        var c = DateComponents()
        c.year = y; c.month = mo; c.day = d; c.hour = h; c.minute = mi; c.second = s
        c.timeZone = TimeZone(identifier: "UTC")
        return Calendar(identifier: .gregorian).date(from: c)!
    }

    // MARK: Sun position — NREL SPA canonical reference case
    // Reda & Andreas (NREL/TP-560-34302): 2003-10-17 12:30:30 LST (UTC-7),
    // lat 39.742476°, lon -105.1786° → azimuth 194.340241°, altitude 39.888378°.
    func testSolarPositionMatchesNRELReference() {
        let date = utc(2003, 10, 17, 19, 30, 30)            // 12:30:30 MST
        let p = SolarEngine.position(date: date, latitude: 39.742476, longitude: -105.1786)
        XCTAssertEqual(p.azimuth, 194.340241, accuracy: 0.3, "azimuth must match SPA reference")
        XCTAssertEqual(p.altitude, 39.888378, accuracy: 0.3, "altitude must match SPA reference")
    }

    // MARK: Sunrise / sunset — San Francisco summer solstice (NOAA published)
    // 2024-06-20 PDT: sunrise ~05:47, sunset ~20:35, day ~14h47m.
    func testSunriseSunsetSanFrancisco() {
        let tz = TimeZone(identifier: "America/Los_Angeles")!
        let date = utc(2024, 6, 20, 19, 0)                  // any instant that day
        let e = SolarEngine.events(date: date, latitude: 37.7749, longitude: -122.4194, timeZone: tz)
        var cal = Calendar(identifier: .gregorian); cal.timeZone = tz
        let sr = cal.dateComponents([.hour, .minute], from: e.sunrise!)
        let ss = cal.dateComponents([.hour, .minute], from: e.sunset!)
        XCTAssertEqual(sr.hour, 5); XCTAssertTrue((44...50).contains(sr.minute!), "sunrise ~05:47, got \(sr.minute!)")
        XCTAssertEqual(ss.hour, 20); XCTAssertTrue((32...38).contains(ss.minute!), "sunset ~20:35, got \(ss.minute!)")
        XCTAssertEqual(e.dayLength / 3600.0, 14.8, accuracy: 0.2, "day length ~14.8h")
        XCTAssertTrue(e.sunrise! < e.solarNoon && e.solarNoon < e.sunset!)
        // Summer sunset is to the NW (azimuth ~300°)
        XCTAssertEqual(e.sunsetAzimuth!, 300, accuracy: 6, "summer sunset bearing NW")
    }

    // MARK: Golden / blue hour ordering sanity
    func testGoldenAndBlueHourBracketSunset() {
        let tz = TimeZone(identifier: "America/Los_Angeles")!
        let date = utc(2024, 6, 20, 19, 0)
        let e = SolarEngine.events(date: date, latitude: 37.7749, longitude: -122.4194, timeZone: tz)
        let gh = e.eveningGoldenHour!, bh = e.eveningBlueHour!
        // golden hour straddles sunset; blue hour follows golden hour
        XCTAssertTrue(gh.start < e.sunset! && e.sunset! < gh.end, "evening golden hour brackets sunset")
        XCTAssertTrue(bh.start >= gh.end, "blue hour starts at/after golden hour ends")
        XCTAssertGreaterThan(gh.duration, 600)   // > 10 min of warm light
    }

    // MARK: Moon phase — known full & new moons (Dec 2024, NASA)
    func testMoonPhaseKnownFullAndNew() {
        // Full moon 2024-12-15 09:02 UTC
        let full = LunarEngine.illumination(utc(2024, 12, 15, 9, 2))
        XCTAssertGreaterThan(full.fraction, 0.97, "near full → ~fully lit, got \(full.fraction)")
        XCTAssertEqual(full.name, "Full Moon")
        // New moon 2024-12-30 22:27 UTC
        let new = LunarEngine.illumination(utc(2024, 12, 30, 22, 27))
        XCTAssertLessThan(new.fraction, 0.04, "near new → ~dark, got \(new.fraction)")
        XCTAssertEqual(new.name, "New Moon")
        // First quarter 2024-12-08 15:27 UTC → ~half lit, waxing
        let fq = LunarEngine.illumination(utc(2024, 12, 8, 15, 27))
        XCTAssertEqual(fq.fraction, 0.5, accuracy: 0.06, "first quarter ~half lit")
        XCTAssertTrue(fq.isWaxing)
    }

    // MARK: Moon position returns valid horizontal coordinates
    func testMoonPositionRanges() {
        let p = LunarEngine.position(date: utc(2024, 12, 15, 4, 0), latitude: 37.7749, longitude: -122.4194)
        XCTAssertTrue((0...360).contains(p.azimuth))
        XCTAssertTrue((-90...90).contains(p.altitude))
    }

    // MARK: Milky Way — galactic core transit altitude identity (independent geometry)
    // At transit, altitude = 90 − |lat − dec|, azimuth ≈ 180° (N. hemisphere, dec < 0).
    func testGalacticCoreTransitGeometry() {
        let lat = 37.7749, lon = -122.4194
        let tz = TimeZone(identifier: "America/Los_Angeles")!
        let n = GalaxyEngine.night(date: utc(2024, 6, 20, 12, 0), latitude: lat, longitude: lon, timeZone: tz)
        let expected = 90 - abs(lat - GalaxyEngine.coreDec)     // 23.29°
        XCTAssertEqual(n.maxAltitude, expected, accuracy: 0.6, "core transit altitude identity")
        let p = GalaxyEngine.position(date: n.transit!, latitude: lat, longitude: lon)
        XCTAssertEqual(p.azimuth, 180, accuracy: 4, "core transits due south")
    }

    func testMilkyWaySeasonSummerNotWinter() {
        let lat = 37.7749, lon = -122.4194, tz = TimeZone(identifier: "America/Los_Angeles")!
        // New moon 2024-06-06 → dark summer night, core up at midnight → window exists.
        XCTAssertNotNil(GalaxyEngine.visibilityWindow(date: utc(2024, 6, 6, 12, 0), latitude: lat, longitude: lon, timeZone: tz),
                        "Milky Way core visible on a dark summer night")
        XCTAssertNil(GalaxyEngine.visibilityWindow(date: utc(2024, 12, 20, 12, 0), latitude: lat, longitude: lon, timeZone: tz),
                     "core transits in daytime in winter → not visible at night")
    }

    // MARK: Photographer's calculators — textbook reference values
    func testPhotoMathReferenceValues() {
        XCTAssertEqual(PhotoMath.hyperfocal(focal: 24, aperture: 8, coc: 0.03), 2.42, accuracy: 0.06)
        XCTAssertEqual(PhotoMath.maxStarShutter(focal: 24), 20.83, accuracy: 0.3)
        XCTAssertEqual(PhotoMath.ndShutter(base: 1.0/125.0, stops: 10), 8.19, accuracy: 0.1)
        let tl = PhotoMath.timelapse(durationSeconds: 1800, intervalSeconds: 3, fps: 24)
        XCTAssertEqual(tl.frames, 600)
        XCTAssertEqual(tl.clipSeconds, 25.0, accuracy: 0.1)
    }

    // MARK: Sky events — known full moon & solstice dates
    func testNextFullMoonAndSolstice() {
        // Full moon 2024-12-15 ~09:02 UTC
        let fm = SkyEvents.nextMoon(full: true, after: utc(2024, 12, 1, 0, 0))
        XCTAssertEqual(fm.timeIntervalSince(utc(2024, 12, 15, 9, 2)) / 86400.0, 0, accuracy: 1.0, "next full moon ~Dec 15")
        // June solstice 2024 ~Jun 20 20:51 UTC
        let e = SkyEvents.nextSolsticeOrEquinox(after: utc(2024, 6, 1, 0, 0))
        XCTAssertEqual(e.kind, "solstice")
        XCTAssertEqual(e.date.timeIntervalSince(utc(2024, 6, 20, 21, 0)) / 86400.0, 0, accuracy: 2.0, "June solstice ~Jun 20")
    }

    // MARK: Real in-app purchase via StoreKitTest (no mocks)
    @MainActor
    func testRealPurchaseUnlocksPro() async throws {
        let session = try SKTestSession(configurationFileNamed: "Suncast")
        session.resetToDefaultState(); session.clearTransactions(); session.disableDialogs = true
        let store = EntitlementStore()
        store.setUnlocked(false)
        try await store.loadProduct()
        XCTAssertNotNil(store.product, "Pro product must load from the StoreKit config")
        let ok = try await store.purchase()
        XCTAssertTrue(ok, "purchase should succeed")
        XCTAssertTrue(store.isUnlocked, "Pro must be unlocked after purchase")
    }
}
