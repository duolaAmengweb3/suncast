import SwiftUI

/// Pro: Milky Way galactic-core planning — rise/transit/set, tonight's dark-sky window, season.
struct MilkyWayView: View {
    let place: PlaceSelection
    let date: Date
    @Environment(\.dismiss) private var dismiss

    private var night: GalaxyEngine.Night {
        GalaxyEngine.night(date: date, latitude: place.latitude, longitude: place.longitude, timeZone: place.timeZone)
    }
    private var window: DateInterval? {
        GalaxyEngine.visibilityWindow(date: date, latitude: place.latitude, longitude: place.longitude, timeZone: place.timeZone)
    }
    private var corePos: GalaxyEngine.Position {
        GalaxyEngine.position(date: date, latitude: place.latitude, longitude: place.longitude)
    }

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red:0.05,green:0.06,blue:0.18), Color(red:0.12,green:0.10,blue:0.28)],
                           startPoint: .top, endPoint: .bottom).ignoresSafeArea()
            ScrollView {
                VStack(spacing: 18) {
                    Capsule().fill(.white.opacity(0.3)).frame(width: 40, height: 5).padding(.top, 8)
                    Image(systemName: "sparkles").font(.system(size: 44)).foregroundStyle(.white).symbolEffect(.pulse)
                    Text("Milky Way").font(.title2.bold()).foregroundStyle(.white)

                    // Tonight's window
                    VStack(alignment: .leading, spacing: 8) {
                        Label("Tonight's dark-sky window", systemImage: "moon.stars.fill")
                            .font(.headline).foregroundStyle(.white)
                        if let w = window {
                            Text(SunFormat.range(w, tz: place.timeZone))
                                .font(.system(.title3, design: .rounded).weight(.bold)).foregroundStyle(Theme.gold)
                            Text("Core above horizon · sky astronomically dark · moon not washing it out.")
                                .font(.caption).foregroundStyle(.white.opacity(0.7))
                        } else {
                            Text("No window tonight").font(.headline).foregroundStyle(.white.opacity(0.85))
                            Text("The core is below the horizon at night, or the moon is too bright. Try a date near new moon in Milky Way season.")
                                .font(.caption).foregroundStyle(.white.opacity(0.7))
                        }
                    }.glassCard()

                    // Core rise / transit / set
                    VStack(spacing: 10) {
                        HStack(spacing: 0) {
                            cell("CORE RISES", SunFormat.time(night.rise, tz: place.timeZone))
                            div; cell("TRANSIT", SunFormat.time(night.transit, tz: place.timeZone))
                            div; cell("SETS", SunFormat.time(night.set, tz: place.timeZone))
                        }
                        HStack(spacing: 0) {
                            cell("DIRECTION NOW", corePos.altitude > 0 ? "\(SunFormat.compass(corePos.azimuth)) · \(Int(corePos.azimuth))°" : "below horizon")
                            div; cell("MAX HEIGHT", "\(Int(night.maxAltitude.rounded()))°")
                        }
                    }.glassCard()

                    Text("Galactic core (Sagittarius). Times calculated on-device.")
                        .font(.caption2).foregroundStyle(.white.opacity(0.5))
                    Spacer()
                }.padding(20)
            }
        }
    }
    private var div: some View { Rectangle().fill(.white.opacity(0.2)).frame(width: 1, height: 34) }
    private func cell(_ t: String, _ v: String) -> some View {
        VStack(spacing: 3) {
            Text(t).font(.caption2.weight(.semibold)).tracking(1).foregroundStyle(.white.opacity(0.6))
            Text(v).font(.subheadline.weight(.semibold).monospacedDigit()).foregroundStyle(.white)
                .minimumScaleFactor(0.7).lineLimit(1)
        }.frame(maxWidth: .infinity)
    }
}
