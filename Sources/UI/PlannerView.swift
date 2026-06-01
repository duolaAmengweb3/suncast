import SwiftUI

/// Pro: plan a shoot — find the days when the sun sets toward a target bearing
/// (e.g. behind a landmark), and compute shadow length/direction at the chosen time.
struct PlannerView: View {
    let place: PlaceSelection
    let date: Date
    @Environment(\.dismiss) private var dismiss

    @State private var targetBearing: Double
    @State private var objectHeight: Double = 1.7   // meters
    @State private var mode = 0                     // 0 = sun (sunset), 1 = moon (moonrise)

    init(place: PlaceSelection, date: Date) {
        self.place = place; self.date = date
        let ss = SolarEngine.events(date: date, latitude: place.latitude,
                                    longitude: place.longitude, timeZone: place.timeZone).sunsetAzimuth ?? 270
        _targetBearing = State(initialValue: ss)
    }

    struct Match { let date: Date; let az: Double; let time: Date?; let phase: String? }

    /// Scan the next 365 days for the sun setting (or the moon rising) within ±3° of the target.
    private var matches: [Match] {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = place.timeZone
        var out: [Match] = []
        for d in 0..<365 {
            guard let day = cal.date(byAdding: .day, value: d, to: cal.startOfDay(for: date)) else { continue }
            if mode == 0 {
                let e = SolarEngine.events(date: day, latitude: place.latitude, longitude: place.longitude, timeZone: place.timeZone)
                if let az = e.sunsetAzimuth, abs(angleDiff(az, targetBearing)) <= 3 {
                    out.append(Match(date: day, az: az, time: e.sunset, phase: nil))
                }
            } else if let (t, az) = moonrise(day) , abs(angleDiff(az, targetBearing)) <= 3 {
                out.append(Match(date: day, az: az, time: t, phase: LunarEngine.illumination(t).name))
            }
            if out.count >= 12 { break }
        }
        return out
    }

    /// Moonrise time + azimuth for a day (altitude up-crossing), or nil if none.
    private func moonrise(_ day: Date) -> (Date, Double)? {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = place.timeZone
        let start = cal.startOfDay(for: day)
        var prev = LunarEngine.position(date: start, latitude: place.latitude, longitude: place.longitude).altitude
        for i in 1...120 {                       // every 12 min
            let t = start.addingTimeInterval(Double(i) * 720)
            let p = LunarEngine.position(date: t, latitude: place.latitude, longitude: place.longitude)
            if prev < 0, p.altitude >= 0 { return (t, p.azimuth) }
            prev = p.altitude
        }
        return nil
    }
    private func angleDiff(_ a: Double, _ b: Double) -> Double {
        var d = a - b; if d > 180 { d -= 360 }; if d < -180 { d += 360 }; return d
    }

    private var sunNow: SolarEngine.Position {
        SolarEngine.position(date: date, latitude: place.latitude, longitude: place.longitude)
    }
    private var shadow: (length: Double, direction: Double)? {
        guard sunNow.altitude > 0.5 else { return nil }
        let len = objectHeight / tan(sunNow.altitude * .pi / 180)
        return (len, (sunNow.azimuth + 180).truncatingRemainder(dividingBy: 360))
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AnimatedSky(altitude: 4)
                ScrollView {
                    VStack(spacing: 16) {
                        // Best days (sun sets / moon rises toward a target bearing)
                        VStack(alignment: .leading, spacing: 12) {
                            Label("Best days", systemImage: "calendar.badge.clock")
                                .font(.headline).foregroundStyle(.white)
                            Picker("", selection: $mode) {
                                Text("Sunset").tag(0); Text("Moonrise").tag(1)
                            }.pickerStyle(.segmented).colorScheme(.dark)
                            Text("Find days when the \(mode == 0 ? "sun sets" : "moon rises") toward \(SunFormat.compass(targetBearing)) · \(Int(targetBearing))°")
                                .font(.caption).foregroundStyle(.white.opacity(0.75))
                            Slider(value: $targetBearing, in: mode == 0 ? 180...360 : 0...360).tint(Theme.gold)
                            ForEach(matches, id: \.date) { m in
                                HStack {
                                    Text(m.date, format: .dateTime.month().day())
                                        .font(.subheadline).foregroundStyle(.white).frame(width: 70, alignment: .leading)
                                    Spacer()
                                    Text(SunFormat.time(m.time, tz: place.timeZone))
                                        .font(.subheadline.monospacedDigit()).foregroundStyle(.white)
                                    Text(m.phase ?? "\(SunFormat.compass(m.az)) \(Int(m.az))°")
                                        .font(.caption2).foregroundStyle(.white.opacity(0.6)).frame(width: 92, alignment: .trailing).lineLimit(1).minimumScaleFactor(0.7)
                                }
                            }
                            if matches.isEmpty {
                                Text("No close matches in the next year — try another bearing.")
                                    .font(.caption).foregroundStyle(.white.opacity(0.6))
                            }
                        }.glassCard()

                        // Shadow calculator
                        VStack(alignment: .leading, spacing: 12) {
                            Label("Shadow", systemImage: "person.fill").font(.headline).foregroundStyle(.white)
                            HStack {
                                Text("Object height").font(.subheadline).foregroundStyle(.white)
                                Spacer()
                                Text("\(objectHeight, specifier: "%.1f") m").foregroundStyle(.white).monospacedDigit()
                            }
                            Slider(value: $objectHeight, in: 0.5...30, step: 0.1).tint(Theme.gold)
                            if let s = shadow {
                                HStack(spacing: 0) {
                                    cell("LENGTH", String(format: "%.1f m", s.length))
                                    div
                                    cell("FALLS", "\(SunFormat.compass(s.direction)) · \(Int(s.direction))°")
                                }
                            } else {
                                Text("The sun is below the horizon — no shadow right now.")
                                    .font(.caption).foregroundStyle(.white.opacity(0.7))
                            }
                            Text("Shadows are longest during golden hour — great for depth.")
                                .font(.caption2).foregroundStyle(.white.opacity(0.6))
                        }.glassCard()
                    }.padding(20)
                }.scrollContentBackground(.hidden)
            }
            .navigationTitle("Plan a shoot").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() }.tint(.white) } }
        }
        .preferredColorScheme(.dark)
    }
    private var div: some View { Rectangle().fill(.white.opacity(0.2)).frame(width: 1, height: 36) }
    private func cell(_ t: String, _ v: String) -> some View {
        VStack(spacing: 3) {
            Text(t).font(.caption2.weight(.semibold)).tracking(1).foregroundStyle(.white.opacity(0.65))
            Text(v).font(.headline.monospacedDigit()).foregroundStyle(.white)
        }.frame(maxWidth: .infinity)
    }
}
