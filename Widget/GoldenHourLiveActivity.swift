import WidgetKit
import ActivityKit
import SwiftUI

/// Lock Screen + Dynamic Island countdown to golden hour.
struct GoldenHourLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: GoldenHourAttributes.self) { context in
            // Lock Screen
            HStack(spacing: 14) {
                Image(systemName: "sun.haze.fill").font(.title).foregroundStyle(.orange)
                VStack(alignment: .leading, spacing: 2) {
                    Text(label(context)).font(.headline)
                    Text(context.attributes.locationName).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Text(countdownTo(context), style: .timer)
                    .font(.system(.title2, design: .rounded).weight(.bold)).monospacedDigit()
                    .frame(width: 92).multilineTextAlignment(.trailing)
            }
            .padding()
            .activityBackgroundTint(Color.orange.opacity(0.18))
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label("Golden hour", systemImage: "sun.haze.fill").font(.caption).foregroundStyle(.orange)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(countdownTo(context), style: .timer).monospacedDigit()
                        .font(.system(.body, design: .rounded).weight(.semibold)).frame(width: 70)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Text("\(label(context)) · \(context.attributes.locationName)").font(.caption)
                }
            } compactLeading: {
                Image(systemName: "sun.haze.fill").foregroundStyle(.orange)
            } compactTrailing: {
                Text(countdownTo(context), style: .timer).monospacedDigit().frame(width: 44)
            } minimal: {
                Image(systemName: "sun.haze.fill").foregroundStyle(.orange)
            }
        }
    }

    private func label(_ c: ActivityViewContext<GoldenHourAttributes>) -> String {
        Date.now >= c.state.goldenStart ? "Golden hour now" : "Golden hour in"
    }
    private func countdownTo(_ c: ActivityViewContext<GoldenHourAttributes>) -> Date {
        Date.now >= c.state.goldenStart ? c.state.goldenEnd : c.state.goldenStart
    }
}
