import Foundation
import UserNotifications

/// Local notifications for upcoming golden / blue hour. Reliable local scheduling —
/// no server, no network dependency (directly answers competitors' "notifications stopped working").
enum NotificationService {
    @discardableResult
    static func requestAuth() async -> Bool {
        (try? await UNUserNotificationCenter.current()
            .requestAuthorization(options: [.alert, .sound])) ?? false
    }

    static func cancelAll() {
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
    }
    static func remove(ids: [String]) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ids)
    }

    /// Schedule a reminder `lead` minutes before a light window starts.
    static func schedule(id: String, title: String, body: String, fireAt: Date) {
        guard fireAt > .now else { return }
        let content = UNMutableNotificationContent()
        content.title = title; content.body = body; content.sound = .default
        let comps = Calendar.current.dateComponents([.year,.month,.day,.hour,.minute], from: fireAt)
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
        let req = UNNotificationRequest(identifier: id, content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(req)
    }

    /// Schedule next full-moon / supermoon and solstice / equinox notifications.
    static func scheduleSkyEvents(fullMoon: Bool, solstice: Bool, from: Date = .now) {
        remove(ids: ["fullmoon", "solstice"])
        if fullMoon {
            let fm = SkyEvents.nextMoon(full: true, after: from)
            let sup = SkyEvents.isSupermoon(fm)
            schedule(id: "fullmoon",
                     title: sup ? "Supermoon tonight 🌕" : "Full moon tonight 🌕",
                     body: "Tonight's full moon\(sup ? " is a supermoon" : "") rises around sunset — great for moonrise shots.",
                     fireAt: Calendar.current.startOfDay(for: fm).addingTimeInterval(18*3600))
        }
        if solstice {
            let e = SkyEvents.nextSolsticeOrEquinox(after: from)
            schedule(id: "solstice", title: "\(e.title) ☀️",
                     body: "\(e.title) today — the sun's path is at its seasonal extreme.",
                     fireAt: Calendar.current.startOfDay(for: e.date).addingTimeInterval(9*3600))
        }
    }

    /// Reschedule today's golden/blue hour reminders for a location.
    static func reschedule(events: SolarEngine.DayEvents, leadMinutes: Int,
                           golden: Bool, blue: Bool, place: String) {
        remove(ids: ["golden", "blue"])
        let lead = TimeInterval(leadMinutes * 60)
        if golden, let g = events.eveningGoldenHour {
            schedule(id: "golden", title: "Golden hour soon ☀️",
                     body: "Golden hour in \(place) starts at \(SunFormat.time(g.start)). Get ready.",
                     fireAt: g.start.addingTimeInterval(-lead))
        }
        if blue, let b = events.eveningBlueHour {
            schedule(id: "blue", title: "Blue hour soon 🌆",
                     body: "Blue hour in \(place) starts at \(SunFormat.time(b.start)).",
                     fireAt: b.start.addingTimeInterval(-lead))
        }
    }
}
