import Foundation

/// Shares today's sun snapshot with the widget via the App Group.
enum SharedStore {
    static let suiteName = "group.com.duolaameng.suncast"
    private static let key = "sun_snapshot"

    static func save(_ snap: SunSnapshot) {
        guard let d = UserDefaults(suiteName: suiteName),
              let data = try? JSONEncoder().encode(snap) else { return }
        d.set(data, forKey: key)
    }

    static func load() -> SunSnapshot? {
        guard let d = UserDefaults(suiteName: suiteName),
              let data = d.data(forKey: key),
              let snap = try? JSONDecoder().decode(SunSnapshot.self, from: data) else { return nil }
        return snap
    }
}
