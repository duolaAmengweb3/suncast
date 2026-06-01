import SwiftUI

struct SettingsView: View {
    @Bindable var settings: AppSettings
    @Binding var showPaywall: Bool
    @EnvironmentObject private var entitlement: EntitlementStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                AnimatedSky(altitude: 3)
                Form {
                    Section {
                        if entitlement.isUnlocked {
                            Label("Suncast Pro unlocked", systemImage: "checkmark.seal.fill")
                                .foregroundStyle(.green)
                        } else {
                            Button { showPaywall = true; dismiss() } label: {
                                Label("Unlock Suncast Pro — \(entitlement.displayPrice)", systemImage: "sparkles")
                            }
                            Button("Restore Purchases") { Task { try? await entitlement.restore() } }
                                .font(.subheadline)
                        }
                    }.listRowBackground(Color.white.opacity(0.1))

                    Section("Reminders") {
                        Toggle("Golden hour reminder", isOn: $settings.goldenHourReminder)
                        Toggle("Blue hour reminder", isOn: $settings.blueHourReminder)
                        Stepper("Remind \(settings.reminderLeadMinutes) min before",
                                value: $settings.reminderLeadMinutes, in: 5...120, step: 5)
                        Toggle("Full moon & supermoon", isOn: $settings.fullMoonReminder)
                        Toggle("Solstice & equinox", isOn: $settings.solsticeReminder)
                    }.listRowBackground(Color.white.opacity(0.1))

                    Section("Sun path") {
                        Toggle("Show solstice & equinox arcs", isOn: $settings.showReferenceArcs)
                    }.listRowBackground(Color.white.opacity(0.1))

                    Section("App Icon") {
                        if entitlement.isUnlocked {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 14) {
                                    iconOption("Default", nil)
                                    iconOption("Dusk", "AltDusk")
                                    iconOption("Dawn", "AltDawn")
                                    iconOption("Day", "AltDay")
                                    iconOption("Night", "AltNight")
                                    iconOption("Mono", "AltMono")
                                }.padding(.vertical, 4)
                            }
                        } else {
                            Button { showPaywall = true; dismiss() } label: {
                                Label("Unlock 5 alternate icons with Pro", systemImage: "app.badge")
                            }
                        }
                    }.listRowBackground(Color.white.opacity(0.1))

                    Section("About") {
                        Link(destination: URL(string: "https://duolaamengweb3.github.io/suncast/privacy.html")!) {
                            Label("Privacy Policy", systemImage: "hand.raised")
                        }
                        Link(destination: URL(string: "https://duolaamengweb3.github.io/suncast/support.html")!) {
                            Label("Support", systemImage: "questionmark.circle")
                        }
                        HStack { Text("Version"); Spacer(); Text("1.0").foregroundStyle(.secondary) }
                    }.listRowBackground(Color.white.opacity(0.1))

                    Section { Text("Sun & moon times are calculated on-device using standard astronomical algorithms. No account, no tracking, fully offline.").font(.caption).foregroundStyle(.white.opacity(0.7)) }
                        .listRowBackground(Color.clear)
                }
                .scrollContentBackground(.hidden).foregroundStyle(.white).tint(Theme.gold)
            }
            .navigationTitle("Settings").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() }.tint(.white) } }
        }
        .preferredColorScheme(.dark)
    }

    private func iconOption(_ label: String, _ name: String?) -> some View {
        Button {
            UIApplication.shared.setAlternateIconName(name) { _ in }
        } label: {
            VStack(spacing: 6) {
                Group {
                    if let name, let img = UIImage(named: name) {
                        Image(uiImage: img).resizable()
                    } else {
                        ZStack {
                            LinearGradient(colors: [Color(red:1,green:0.62,blue:0.30), Color(red:0.59,green:0.18,blue:0.47)],
                                           startPoint: .top, endPoint: .bottom)
                            Image(systemName: "sun.haze.fill").foregroundStyle(.white)
                        }
                    }
                }
                .frame(width: 60, height: 60).clipShape(RoundedRectangle(cornerRadius: 14))
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(.white.opacity(0.3)))
                Text(label).font(.caption2).foregroundStyle(.white)
            }
            .accessibilityLabel("\(label) app icon")
        }.buttonStyle(.plain)
    }
}
