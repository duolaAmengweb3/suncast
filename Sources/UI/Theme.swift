import SwiftUI

// MARK: - Suncast 2026 design language — warm, immersive, cinematic glass

enum Theme {
    static let gold = Color(red: 1.0, green: 0.78, blue: 0.36)
    static let amber = Color(red: 1.0, green: 0.55, blue: 0.26)
    static let rose = Color(red: 0.98, green: 0.42, blue: 0.46)
    static let blueHour = Color(red: 0.50, green: 0.58, blue: 0.98)

    /// Rich multi-stop sky driven by the sun's altitude (cinematic, not a flat 2-stop gradient).
    static func skyStops(altitude: Double) -> [Color] {
        switch altitude {
        case 12...:        return [Color(red:0.16,green:0.42,blue:0.82), Color(red:0.40,green:0.66,blue:0.95), Color(red:0.74,green:0.86,blue:0.98)]
        case 6..<12:       return [Color(red:0.33,green:0.50,blue:0.86), Color(red:0.78,green:0.66,blue:0.74), Color(red:1.00,green:0.74,blue:0.52)]
        case -4..<6:       return [Color(red:0.55,green:0.30,blue:0.55), Color(red:1.00,green:0.52,blue:0.34), Color(red:1.00,green:0.78,blue:0.45)] // golden
        case -6..<(-4):    return [Color(red:0.20,green:0.18,blue:0.46), Color(red:0.62,green:0.34,blue:0.55), Color(red:1.00,green:0.56,blue:0.42)] // blue hour
        case -12..<(-6):   return [Color(red:0.09,green:0.11,blue:0.32), Color(red:0.25,green:0.20,blue:0.46), Color(red:0.55,green:0.34,blue:0.50)]
        default:           return [Color(red:0.03,green:0.05,blue:0.16), Color(red:0.07,green:0.09,blue:0.24), Color(red:0.14,green:0.14,blue:0.32)]
        }
    }
    static func sky(altitude: Double) -> LinearGradient {
        LinearGradient(colors: skyStops(altitude: altitude), startPoint: .top, endPoint: .bottom)
    }
    static func isNight(_ altitude: Double) -> Bool { altitude < -6 }
}

/// Immersive animated sky: layered gradient + sun bloom + drifting god-rays + (at night) stars.
struct AnimatedSky: View {
    var altitude: Double
    @State private var drift = false
    @State private var bloom = false

    var body: some View {
        ZStack {
            Theme.sky(altitude: altitude)
            // horizon glow band
            LinearGradient(colors: [.clear, Theme.amber.opacity(altitude < 8 ? 0.35 : 0.12)],
                           startPoint: .center, endPoint: .bottom)
                .blendMode(.plusLighter).ignoresSafeArea()
            // sun bloom
            RadialGradient(colors: [Theme.gold.opacity(bloom ? 0.42 : 0.30), .clear],
                           center: .init(x: 0.72, y: 0.34), startRadius: 0, endRadius: 380)
                .blendMode(.plusLighter)
                .offset(x: drift ? -22 : 18, y: drift ? 14 : -8).blur(radius: 24)
            // soft god-rays
            if altitude > -6 {
                AngularGradient(colors: [.white.opacity(0.0), .white.opacity(0.06), .white.opacity(0.0),
                                         .white.opacity(0.05), .white.opacity(0.0)],
                                center: .init(x: 0.72, y: 0.30))
                    .blendMode(.plusLighter).blur(radius: 8).opacity(0.7)
            }
            // stars at night
            if Theme.isNight(altitude) { Starfield() }
            // film grain — the texture that makes the gradient read as cinematic, not flat plastic
            FilmGrain()
        }
        .ignoresSafeArea()
        .onAppear {
            withAnimation(.easeInOut(duration: 11).repeatForever(autoreverses: true)) { drift = true }
            withAnimation(.easeInOut(duration: 4.5).repeatForever(autoreverses: true)) { bloom = true }
        }
    }
}

/// Subtle film grain across the whole scene — adds filmic texture & kills gradient banding.
struct FilmGrain: View {
    var opacity: Double = 0.06
    var body: some View {
        Canvas { ctx, size in
            var seed: UInt64 = 9_173_221
            func rnd() -> Double { seed = seed &* 6364136223846793005 &+ 1442695040888963407; return Double(seed >> 11) / Double(1 << 53) }
            let n = Int(size.width * size.height / 900)
            for _ in 0..<n {
                let x = rnd() * size.width, y = rnd() * size.height
                let bright = rnd() > 0.5
                ctx.fill(Path(CGRect(x: x, y: y, width: 1.1, height: 1.1)),
                         with: .color((bright ? Color.white : Color.black).opacity(rnd() * 0.5 + 0.2)))
            }
        }
        .opacity(opacity).blendMode(.overlay).allowsHitTesting(false).ignoresSafeArea()
    }
}

private struct Starfield: View {
    var body: some View {
        Canvas { ctx, size in
            var seed: UInt64 = 88_531
            func rnd() -> Double { seed = seed &* 6364136223846793005 &+ 1442695040888963407; return Double(seed >> 11) / Double(1 << 53) }
            for _ in 0..<70 {
                let x = rnd() * size.width, y = rnd() * size.height * 0.6
                let r = rnd() * 1.4 + 0.3
                ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: r, height: r)),
                         with: .color(.white.opacity(rnd() * 0.6 + 0.2)))
            }
        }.ignoresSafeArea()
    }
}

// MARK: - Premium warm glass

struct GlassCard<Content: View>: View {
    var padding: CGFloat = 20
    @ViewBuilder var content: Content
    private let r: CGFloat = 26
    var body: some View {
        content.padding(padding).frame(maxWidth: .infinity, alignment: .leading)
            // Tonal darken (pure black, no hue cast) so the panel stays in the SAME warm family as
            // the gradient — a recessed deeper-amber, never a clashing grey box.
            .background {
                RoundedRectangle(cornerRadius: r, style: .continuous)
                    .fill(LinearGradient(colors: [.black.opacity(0.14), .black.opacity(0.24)],
                                         startPoint: .top, endPoint: .bottom))
            }
            // crisp bright top hairline → the modern "lit edge"
            .overlay {
                RoundedRectangle(cornerRadius: r, style: .continuous)
                    .strokeBorder(LinearGradient(colors: [.white.opacity(0.30), .white.opacity(0.06)],
                                                 startPoint: .top, endPoint: .bottom), lineWidth: 0.6)
            }
            .shadow(color: .black.opacity(0.20), radius: 20, y: 10)
    }
}
extension View { func glassCard(_ p: CGFloat = 20) -> some View { GlassCard(padding: p) { self } } }

extension Font {
    /// Big rounded display numerals for the hero.
    static func display(_ size: CGFloat) -> Font { .system(size: size, weight: .bold, design: .rounded) }
}

// MARK: - Sun trajectory arc (cinematic hero)

struct SunArcView: View {
    let date: Date
    let latitude: Double
    let longitude: Double
    let timeZone: TimeZone
    var showReferences: Bool = true
    @State private var glow = false
    @State private var animate: CGFloat = 0

    private struct P { let x: Double; let alt: Double }

    private func samples(for day: Date) -> [P] {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = timeZone
        let start = cal.startOfDay(for: day)
        return stride(from: 0, through: 1.0, by: 1.0 / 120.0).map { f in
            let d = start.addingTimeInterval(f * 86400)
            return P(x: f, alt: SolarEngine.position(date: d, latitude: latitude, longitude: longitude).altitude)
        }
    }
    private func samples() -> [P] { samples(for: date) }
    private func referenceDay(month: Int, day: Int) -> Date {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = timeZone
        let year = cal.component(.year, from: date)
        return cal.date(from: DateComponents(year: year, month: month, day: day)) ?? date
    }
    private func point(_ p: P, w: Double, horizonY: Double, maxAlt: Double) -> CGPoint {
        CGPoint(x: p.x * w, y: horizonY - (p.alt / maxAlt) * (horizonY - 14))
    }
    private var nowFraction: Double {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = timeZone
        let start = cal.startOfDay(for: date)
        return min(max(date.timeIntervalSince(start) / 86400, 0), 1)
    }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let pts = samples()
            let juneRef = showReferences ? samples(for: referenceDay(month: 6, day: 21)) : []
            let maxAlt = max((pts.map(\.alt) + juneRef.map(\.alt)).max() ?? 30, 10)
            let horizonY = h * 0.74
            let sunAlt = SolarEngine.position(date: date, latitude: latitude, longitude: longitude).altitude
            let sunPt = point(P(x: nowFraction, alt: sunAlt), w: w, horizonY: horizonY, maxAlt: maxAlt)
            let cg = pts.map { point($0, w: w, horizonY: horizonY, maxAlt: maxAlt) }

            ZStack {
                // golden + blue hour bands
                ForEach(Array(pts.enumerated()), id: \.offset) { _, p in
                    if p.alt >= -6 && p.alt <= 6 {
                        Rectangle().fill((p.alt >= -4 ? Theme.gold : Theme.blueHour).opacity(0.16))
                            .frame(width: w / 120 + 1, height: h).position(x: p.x * w, y: h / 2)
                    }
                }
                // area fill under today's curve
                Path { path in
                    path.move(to: CGPoint(x: 0, y: horizonY))
                    for c in cg { path.addLine(to: c) }
                    path.addLine(to: CGPoint(x: w, y: horizonY)); path.closeSubpath()
                }.fill(LinearGradient(colors: [Theme.gold.opacity(0.28), .clear], startPoint: .top, endPoint: .bottom))
                // soft horizon glow line (no heavy grey band)
                Path { p in p.move(to: .init(x: 0, y: horizonY)); p.addLine(to: .init(x: w, y: horizonY)) }
                    .stroke(LinearGradient(colors: [.clear, .white.opacity(0.5), .clear], startPoint: .leading, endPoint: .trailing), lineWidth: 1)
                // reference arcs
                if showReferences {
                    ForEach([("jun",6,21),("equ",3,20),("dec",12,21)], id: \.0) { _, m, dd in
                        let rp = samples(for: referenceDay(month: m, day: dd)).map { point($0, w: w, horizonY: horizonY, maxAlt: maxAlt) }
                        Path { path in if let f = rp.first { path.move(to: f); for c in rp.dropFirst() { path.addLine(to: c) } } }
                            .stroke(.white.opacity(0.16), style: .init(lineWidth: 1.3, dash: [2, 5]))
                    }
                }
                // today's path
                Path { path in if let f = cg.first { path.move(to: f); for c in cg.dropFirst() { path.addLine(to: c) } } }
                    .trim(from: 0, to: animate)
                    .stroke(LinearGradient(colors: [.white.opacity(0.45), Theme.gold, Theme.amber, .white.opacity(0.45)],
                                           startPoint: .leading, endPoint: .trailing),
                            style: .init(lineWidth: 3.5, lineCap: .round))
                    .shadow(color: Theme.gold.opacity(0.6), radius: 8)
                // current sun
                if sunAlt > -8 {
                    ZStack {
                        Circle().fill(Theme.gold).frame(width: 26, height: 26)
                            .shadow(color: Theme.gold.opacity(glow ? 0.95 : 0.55), radius: glow ? 22 : 10)
                        Circle().stroke(.white.opacity(0.9), lineWidth: 2).frame(width: 26, height: 26)
                    }.position(sunPt)
                }
            }
            .onAppear {
                withAnimation(.easeOut(duration: 1.2)) { animate = 1 }
                withAnimation(.easeInOut(duration: 2.8).repeatForever(autoreverses: true)) { glow = true }
            }
        }
    }
}
