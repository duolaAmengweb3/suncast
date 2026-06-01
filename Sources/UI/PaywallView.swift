import SwiftUI

struct PaywallView: View {
    @EnvironmentObject private var entitlement: EntitlementStore
    @Environment(\.dismiss) private var dismiss
    @State private var buying = false

    // Every perk maps to a real, gated Pro feature (AR / map / moon / saved places).
    private let perks: [(String, String, String)] = [
        ("sparkles", "Milky Way & astro", "Galactic core window, season & moon planner"),
        ("camera.viewfinder", "Live AR sky", "See the sun & moon path in your camera"),
        ("map.fill", "Sun-path map", "Sunrise, sunset & sun direction on the map"),
        ("slider.horizontal.3", "Pro photo tools", "Depth of field, exposure, ND, time-lapse, star trails"),
        ("mappin.and.ellipse", "Plan & save", "Best sun/moon days, shadows & unlimited places")
    ]

    var body: some View {
        ZStack {
            Theme.sky(altitude: -3).ignoresSafeArea()
            ScrollView {
                VStack(spacing: 18) {
                    Image(systemName: "sun.haze.fill").font(.system(size: 50)).foregroundStyle(.white)
                        .symbolEffect(.pulse).padding(.top, 30)
                    Text("Suncast Pro").font(.largeTitle.bold()).foregroundStyle(.white)
                    Text("Pay once. Yours forever. No subscription.")
                        .font(.subheadline).foregroundStyle(.white.opacity(0.85))
                    VStack(spacing: 12) {
                        ForEach(perks, id: \.0) { p in
                            HStack(spacing: 14) {
                                Image(systemName: p.0).font(.title3).foregroundStyle(.white).frame(width: 30)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(p.1).font(.subheadline.weight(.semibold)).foregroundStyle(.white)
                                    Text(p.2).font(.caption).foregroundStyle(.white.opacity(0.7))
                                }
                                Spacer()
                            }
                        }
                    }.glassCard()
                    Button {
                        buying = true
                        Task { _ = try? await entitlement.purchase(); buying = false
                               if entitlement.isUnlocked { dismiss() } }
                    } label: {
                        Text(buying ? "…" : "Unlock for \(entitlement.displayPrice)")
                            .font(.headline).frame(maxWidth: .infinity).padding(.vertical, 6)
                    }
                    .buttonStyle(.borderedProminent).controlSize(.large)
                    .tint(.white.opacity(0.28)).foregroundStyle(.white)
                    .accessibilityIdentifier("purchasePro")
                    Button("Restore") { Task { try? await entitlement.restore(); if entitlement.isUnlocked { dismiss() } } }
                        .font(.footnote).tint(.white.opacity(0.85))
                    Text("One-time purchase. No ads, no subscription, no account.")
                        .font(.caption2).foregroundStyle(.white.opacity(0.6)).multilineTextAlignment(.center)
                }.padding(20)
            }
            .overlay(alignment: .topTrailing) {
                Button { dismiss() } label: { Image(systemName: "xmark.circle.fill") }
                    .tint(.white.opacity(0.8)).padding()
            }
        }
    }
}
