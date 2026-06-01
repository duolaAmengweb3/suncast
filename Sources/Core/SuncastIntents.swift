import AppIntents

/// "When is golden hour?" — reads the latest on-device snapshot the app published.
/// No location permission needed inside the intent; fully offline.
struct GoldenHourIntent: AppIntent {
    static var title: LocalizedStringResource = "Today's Golden Hour"
    static var description = IntentDescription("Get today's golden hour window and sunset time for your location.")
    static var openAppWhenRun: Bool = false

    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let s = SharedStore.load(),
              let start = s.goldenStart, let end = s.goldenEnd else {
            return .result(dialog: "Open Suncast once to set your location, then ask again.")
        }
        let window = DateInterval(start: start, end: end)
        var line = "Golden hour in \(s.locationName) is \(SunFormat.range(window))."
        if let ss = s.sunset {
            line += " Sunset is at \(SunFormat.time(ss)) toward the \(SunFormat.compass(s.sunAzimuth))."
        }
        return .result(dialog: IntentDialog(stringLiteral: line))
    }
}

struct SuncastShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: GoldenHourIntent(),
            phrases: [
                "When is golden hour in \(.applicationName)",
                "Golden hour with \(.applicationName)",
                "Ask \(.applicationName) for sunset time"
            ],
            shortTitle: "Golden Hour",
            systemImageName: "sun.haze.fill"
        )
    }
}
