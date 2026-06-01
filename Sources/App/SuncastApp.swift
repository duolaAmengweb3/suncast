import SwiftUI
import SwiftData

@main
struct SuncastApp: App {
    @StateObject private var entitlement = EntitlementStore.shared
    let container: ModelContainer

    init() {
        let args = ProcessInfo.processInfo.arguments
        // Deterministic state for UI tests / screenshots
        MainActor.assumeIsolated {
            if args.contains("--reset") { EntitlementStore.shared.setUnlocked(false) }
            if args.contains("--uitestPro") || args.contains("--screenshots") {
                EntitlementStore.shared.setUnlocked(true)
            }
        }
        let isUnitTest = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
        let inMemory = args.contains("--reset") || args.contains("--screenshots") || isUnitTest
        // groupContainer: .none — the app has an App Group entitlement (for the widget snapshot),
        // but the SwiftData store must NOT live in the group container (sim permission error / crash).
        let config = ModelConfiguration(isStoredInMemoryOnly: inMemory, groupContainer: .none)
        if let c = try? ModelContainer(for: SkyLocation.self, AppSettings.self, configurations: config) {
            container = c
        } else {
            // Incompatible/stale on-disk store → reset it and recreate (no data loss pre-launch).
            try? FileManager.default.removeItem(at: config.url)
            let fresh = ModelConfiguration(isStoredInMemoryOnly: inMemory, groupContainer: .none)
            container = try! ModelContainer(for: SkyLocation.self, AppSettings.self, configurations: fresh)
        }
    }

    var body: some Scene {
        WindowGroup { RootView().environmentObject(entitlement) }
            .modelContainer(container)
    }
}
