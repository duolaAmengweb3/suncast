import SwiftUI

struct OnboardingView: View {
    let onDone: () -> Void
    @StateObject private var location = LocationService()

    var body: some View {
        ZStack {
            AnimatedSky(altitude: 2)
            VStack(spacing: 22) {
                Spacer()
                Image(systemName: "sun.haze.fill")
                    .font(.system(size: 64)).foregroundStyle(.white).symbolEffect(.pulse)
                Text("Suncast").font(.system(size: 40, weight: .bold, design: .rounded)).foregroundStyle(.white)
                Text("Know exactly when golden hour starts —\nand where the sun will set.")
                    .font(.title3).foregroundStyle(.white.opacity(0.9)).multilineTextAlignment(.center)
                VStack(alignment: .leading, spacing: 14) {
                    row("sun.max.fill", "Golden & blue hour", "Precise times for any place, any date")
                    row("location.north.line.fill", "Sun & moon direction", "See exactly where they rise and set")
                    row("bell.badge.fill", "Reminders & widgets", "Never miss the light")
                }.padding(.vertical, 8).glassCard()
                Spacer()
                Button {
                    location.request()
                    onDone()
                } label: {
                    Text("Get started").font(.headline).frame(maxWidth: .infinity).padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent).controlSize(.large).tint(.white.opacity(0.3))
                .foregroundStyle(.white).accessibilityIdentifier("getStarted")
                Text("Free to use. No account. Fully offline.")
                    .font(.caption).foregroundStyle(.white.opacity(0.65))
            }.padding(24)
        }
    }

    private func row(_ icon: String, _ title: String, _ sub: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon).font(.title3).foregroundStyle(Theme.gold).frame(width: 30)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(.white)
                Text(sub).font(.caption).foregroundStyle(.white.opacity(0.7))
            }
            Spacer()
        }
    }
}
