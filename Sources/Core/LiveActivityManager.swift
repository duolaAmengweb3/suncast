import Foundation
import ActivityKit

/// Starts/ends the golden-hour countdown Live Activity.
enum LiveActivityManager {
    static var isRunning: Bool { !Activity<GoldenHourAttributes>.activities.isEmpty }

    @discardableResult
    static func start(locationName: String, golden: DateInterval) -> Bool {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return false }
        guard golden.end > .now else { return false }
        end()   // replace any existing
        let attrs = GoldenHourAttributes(locationName: locationName)
        let state = GoldenHourAttributes.ContentState(goldenStart: golden.start, goldenEnd: golden.end)
        do {
            _ = try Activity.request(attributes: attrs,
                                     content: .init(state: state, staleDate: golden.end))
            return true
        } catch { return false }
    }

    static func end() {
        for a in Activity<GoldenHourAttributes>.activities {
            Task { await a.end(nil, dismissalPolicy: .immediate) }
        }
    }
}
