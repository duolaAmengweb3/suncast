import Foundation
import SwiftData
import CoreLocation

/// A saved place the user plans light for (current location, home, a shoot spot, a trip).
@Model
final class SkyLocation {
    var name: String
    var latitude: Double
    var longitude: Double
    var timeZoneIdentifier: String
    var sortIndex: Int
    var createdAt: Date

    init(name: String, latitude: Double, longitude: Double,
         timeZoneIdentifier: String? = nil, sortIndex: Int = 0) {
        self.name = name; self.latitude = latitude; self.longitude = longitude
        self.timeZoneIdentifier = timeZoneIdentifier ?? Self.approxTimeZone(longitude: longitude)
        self.sortIndex = sortIndex; self.createdAt = .now
    }
    var coordinate: CLLocationCoordinate2D { .init(latitude: latitude, longitude: longitude) }
    var timeZone: TimeZone { TimeZone(identifier: timeZoneIdentifier) ?? .current }

    /// Fallback when no IANA id is known: approximate from longitude (±15° per hour).
    static func approxTimeZone(longitude: Double) -> String {
        let h = Int((longitude / 15).rounded())
        return TimeZone(secondsFromGMT: h * 3600)?.identifier ?? "UTC"
    }
}

@Model
final class AppSettings {
    var onboarded: Bool
    var goldenHourReminder: Bool      // notify before evening golden hour
    var blueHourReminder: Bool
    var reminderLeadMinutes: Int      // how early to notify
    var showReferenceArcs: Bool       // solstice/equinox arcs on the sun path
    var fullMoonReminder: Bool        // notify on full moon / supermoon
    var solsticeReminder: Bool        // notify on solstice / equinox

    init(onboarded: Bool = false, goldenHourReminder: Bool = true,
         blueHourReminder: Bool = false, reminderLeadMinutes: Int = 30,
         showReferenceArcs: Bool = true, fullMoonReminder: Bool = false,
         solsticeReminder: Bool = false) {
        self.onboarded = onboarded
        self.goldenHourReminder = goldenHourReminder
        self.blueHourReminder = blueHourReminder
        self.reminderLeadMinutes = reminderLeadMinutes
        self.showReferenceArcs = showReferenceArcs
        self.fullMoonReminder = fullMoonReminder
        self.solsticeReminder = solsticeReminder
    }
}

// (SunSnapshot + SunFormat moved to Sources/Shared/SunShared.swift — shared with the widget target.)
