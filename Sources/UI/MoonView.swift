import SwiftUI

/// Pro: moon phase, illumination, rise/set and direction — for night & astro planning.
struct MoonView: View {
    let place: PlaceSelection
    let date: Date
    @Environment(\.dismiss) private var dismiss

    private var illum: LunarEngine.Illumination { LunarEngine.illumination(date) }
    private var pos: LunarEngine.Position {
        LunarEngine.position(date: date, latitude: place.latitude, longitude: place.longitude)
    }

    /// Moonrise / moonset by scanning altitude zero-crossings across the local day.
    private var riseSet: (rise: Date?, set: Date?) {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = place.timeZone
        let start = cal.startOfDay(for: date)
        var prev = LunarEngine.position(date: start, latitude: place.latitude, longitude: place.longitude).altitude
        var rise: Date?, set: Date?
        for i in 1...288 {                              // every 5 minutes
            let t = start.addingTimeInterval(Double(i) * 300)
            let alt = LunarEngine.position(date: t, latitude: place.latitude, longitude: place.longitude).altitude
            if prev < 0, alt >= 0, rise == nil { rise = t }
            if prev >= 0, alt < 0, set == nil { set = t }
            prev = alt
        }
        return (rise, set)
    }

    var body: some View {
        ZStack {
            AnimatedSky(altitude: -10)
            VStack(spacing: 22) {
                Capsule().fill(.white.opacity(0.3)).frame(width: 40, height: 5).padding(.top, 8)
                Text("Moon").font(.title2.bold()).foregroundStyle(.white)
                MoonDisk(fraction: illum.fraction, waxing: illum.isWaxing).frame(width: 150, height: 150)
                Text(illum.name).font(.title3.weight(.semibold)).foregroundStyle(.white)
                Text("\(Int((illum.fraction * 100).rounded()))% illuminated")
                    .font(.subheadline).foregroundStyle(.white.opacity(0.8))
                HStack(spacing: 0) {
                    cell("MOONRISE", SunFormat.time(riseSet.rise, tz: place.timeZone))
                    div
                    cell("MOONSET", SunFormat.time(riseSet.set, tz: place.timeZone))
                }.glassCard(16)
                HStack(spacing: 0) {
                    cell("DIRECTION", "\(SunFormat.compass(pos.azimuth)) · \(Int(pos.azimuth.rounded()))°")
                    div
                    cell("ALTITUDE", "\(Int(pos.altitude.rounded()))°")
                }.glassCard(16)
                Spacer()
            }.padding(20)
        }
        .presentationDetents([.large])
    }
    private var div: some View { Rectangle().fill(.white.opacity(0.2)).frame(width: 1, height: 36) }
    private func cell(_ t: String, _ v: String) -> some View {
        VStack(spacing: 3) {
            Text(t).font(.caption2.weight(.semibold)).tracking(1).foregroundStyle(.white.opacity(0.65))
            Text(v).font(.headline.monospacedDigit()).foregroundStyle(.white)
        }.frame(maxWidth: .infinity)
    }
}

/// A moon disk rendered with the lit fraction on the correct limb.
struct MoonDisk: View {
    let fraction: Double   // 0…1
    let waxing: Bool
    var body: some View {
        ZStack {
            Circle().fill(Color(white: 0.16))
            Circle().fill(
                LinearGradient(colors: [Color(white: 0.95), Color(white: 0.78)],
                               startPoint: .topLeading, endPoint: .bottomTrailing))
                .mask {
                    GeometryReader { g in
                        let w = g.size.width
                        // Approximate terminator: scale a half-disk by (2*fraction-1).
                        let k = CGFloat(2 * fraction - 1)
                        ZStack {
                            if fraction >= 0.5 { Circle() }                    // gibbous: most lit
                            Ellipse().frame(width: w * abs(k), height: w)
                                .position(x: w/2, y: w/2)
                                .blendMode(fraction >= 0.5 ? .normal : .destinationOut)
                        }
                        .frame(width: w, height: w)
                        .scaleEffect(x: waxing ? 1 : -1, y: 1)   // lit limb side
                    }
                }
            Circle().stroke(.white.opacity(0.25), lineWidth: 1)
        }
        .shadow(color: .white.opacity(0.3), radius: 14)
    }
}
