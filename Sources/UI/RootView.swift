import SwiftUI
import SwiftData

struct RootView: View {
    @Environment(\.modelContext) private var context
    @Query private var settingsList: [AppSettings]
    private var settings: AppSettings? { settingsList.first }

    var body: some View {
        Group {
            if let s = settings, s.onboarded {
                HomeView(settings: s)
            } else {
                OnboardingView(onDone: finishOnboarding)
            }
        }
        .task {
            let args = ProcessInfo.processInfo.arguments
            if args.contains("--reset") {
                try? context.delete(model: AppSettings.self)
                try? context.delete(model: SkyLocation.self)
            }
            if args.contains("--screenshots") { seedScreenshots(); return }
            if settings == nil { context.insert(AppSettings()); try? context.save() }
        }
    }

    private func finishOnboarding() {
        let s = settings ?? { let n = AppSettings(); context.insert(n); return n }()
        s.onboarded = true; try? context.save()
    }

    /// Stage representative data for App Store screenshots (real computed numbers, never shipped).
    private func seedScreenshots() {
        EntitlementStore.shared.setUnlocked(true)
        let s = settings ?? { let n = AppSettings(); context.insert(n); return n }()
        s.onboarded = true
        if (try? context.fetch(FetchDescriptor<SkyLocation>()))?.isEmpty ?? true {
            context.insert(SkyLocation(name: "Santorini", latitude: 36.393, longitude: 25.461, timeZoneIdentifier: "Europe/Athens", sortIndex: 0))
            context.insert(SkyLocation(name: "Banff", latitude: 51.178, longitude: -115.571, timeZoneIdentifier: "America/Edmonton", sortIndex: 1))
            context.insert(SkyLocation(name: "Kyoto", latitude: 35.011, longitude: 135.768, timeZoneIdentifier: "Asia/Tokyo", sortIndex: 2))
        }
        try? context.save()
    }
}
