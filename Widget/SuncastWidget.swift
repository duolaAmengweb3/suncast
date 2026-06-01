import WidgetKit
import SwiftUI

struct SunEntry: TimelineEntry {
    let date: Date
    let snapshot: SunSnapshot?
}

struct SunProvider: TimelineProvider {
    func placeholder(in context: Context) -> SunEntry {
        SunEntry(date: .now, snapshot: SunSnapshot(locationName: "Santorini",
            goldenStart: .now.addingTimeInterval(3600), goldenEnd: .now.addingTimeInterval(6600),
            sunset: .now.addingTimeInterval(5400), sunAzimuth: 285, sunAltitude: 12, updatedAt: .now))
    }
    func getSnapshot(in context: Context, completion: @escaping (SunEntry) -> Void) {
        completion(SunEntry(date: .now, snapshot: SharedStore.load() ?? placeholder(in: context).snapshot))
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<SunEntry>) -> Void) {
        let entry = SunEntry(date: .now, snapshot: SharedStore.load())
        // Refresh in ~30 min; data is computed locally so this never needs network.
        completion(Timeline(entries: [entry], policy: .after(.now.addingTimeInterval(1800))))
    }
}

struct SuncastWidgetView: View {
    @Environment(\.widgetFamily) var family
    let entry: SunEntry

    var body: some View {
        switch family {
        case .accessoryInline:
            if let g = entry.snapshot?.goldenStart {
                Text("☀️ Golden \(g, style: .time)")
            } else { Text("☀️ Suncast") }
        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                VStack(spacing: 0) {
                    Image(systemName: "sun.max.fill").font(.title3)
                    if let g = entry.snapshot?.goldenStart { Text(g, style: .time).font(.caption2) }
                }
            }
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 2) {
                Label("Golden hour", systemImage: "sun.max.fill").font(.caption.weight(.semibold))
                Text(SunFormat.range(window)).font(.caption2)
                if let ss = entry.snapshot?.sunset {
                    Text("Sunset \(SunFormat.time(ss)) · \(dir)").font(.caption2).foregroundStyle(.secondary)
                }
            }
        default:
            home
        }
    }

    private var window: DateInterval? {
        guard let s = entry.snapshot?.goldenStart, let e = entry.snapshot?.goldenEnd else { return nil }
        return DateInterval(start: s, end: e)
    }
    private var dir: String { entry.snapshot.map { SunFormat.compass($0.sunAzimuth) } ?? "—" }

    private var home: some View {
        ZStack {
            LinearGradient(colors: [Color(red:1,green:0.62,blue:0.30), Color(red:0.98,green:0.45,blue:0.46)],
                           startPoint: .top, endPoint: .bottom)
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Image(systemName: "sun.haze.fill"); Text(entry.snapshot?.locationName ?? "Suncast")
                        .font(.caption.weight(.semibold)).lineLimit(1)
                    Spacer()
                }.foregroundStyle(.white.opacity(0.95))
                Spacer(minLength: 0)
                if let g = entry.snapshot?.goldenStart {
                    Text("Golden hour").font(.caption2).foregroundStyle(.white.opacity(0.85))
                    Text(g, style: .time).font(.system(.title2, design: .rounded).weight(.bold))
                        .foregroundStyle(.white)
                    if family == .systemMedium {
                        Text(SunFormat.range(window)).font(.caption).foregroundStyle(.white.opacity(0.9))
                    }
                }
                if let ss = entry.snapshot?.sunset {
                    Text("Sunset \(SunFormat.time(ss)) · \(dir)")
                        .font(.caption2).foregroundStyle(.white.opacity(0.9))
                }
            }.padding(14)
        }
    }
}

struct SuncastWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "SuncastWidget", provider: SunProvider()) { entry in
            SuncastWidgetView(entry: entry).containerBackground(.clear, for: .widget)
        }
        .configurationDisplayName("Golden Hour")
        .description("Today's golden hour, sunset time and sun direction.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

@main
struct SuncastWidgetBundle: WidgetBundle {
    var body: some Widget {
        SuncastWidget()
        GoldenHourLiveActivity()
    }
}
