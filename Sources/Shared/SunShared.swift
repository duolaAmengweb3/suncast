import Foundation
import ActivityKit

/// Live Activity for the golden-hour countdown (shared by app + widget extension).
struct GoldenHourAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var goldenStart: Date
        var goldenEnd: Date
    }
    var locationName: String
}

/// Snapshot shared with the widget via the App Group (Codable, no SwiftData dependency).
struct SunSnapshot: Codable {
    var locationName: String
    var goldenStart: Date?
    var goldenEnd: Date?
    var sunset: Date?
    var sunAzimuth: Double
    var sunAltitude: Double
    var updatedAt: Date
}

/// Formatting helpers shared by the app + the widget.
enum SunFormat {
    static func time(_ date: Date?, tz: TimeZone = .current) -> String {
        guard let date else { return "—" }
        let f = DateFormatter(); f.timeZone = tz; f.dateFormat = "h:mm a"
        return f.string(from: date)
    }
    static func range(_ i: DateInterval?, tz: TimeZone = .current) -> String {
        guard let i else { return "—" }
        return "\(time(i.start, tz: tz)) – \(time(i.end, tz: tz))"
    }
    static func duration(_ secs: TimeInterval) -> String {
        let m = Int(secs / 60); return "\(m / 60)h \(m % 60)m"
    }
    /// Compass bearing → 16-point label, e.g. 295° → "WNW".
    static func compass(_ deg: Double) -> String {
        let points = ["N","NNE","NE","ENE","E","ESE","SE","SSE","S","SSW","SW","WSW","W","WNW","NW","NNW"]
        let i = Int((deg.truncatingRemainder(dividingBy: 360) / 22.5).rounded()) % 16
        return points[(i + 16) % 16]
    }
}
