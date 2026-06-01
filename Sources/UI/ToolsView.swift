import SwiftUI

/// Pro: photographer's calculators (depth of field, exposure, ND, time-lapse, star trails).
struct ToolsView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var tab = 0

    var body: some View {
        NavigationStack {
            ZStack {
                AnimatedSky(altitude: 4)
                ScrollView {
                    VStack(spacing: 16) {
                        Picker("", selection: $tab) {
                            Text("DoF").tag(0); Text("Exposure").tag(1); Text("ND").tag(2)
                            Text("Time-lapse").tag(3); Text("Stars").tag(4)
                        }.pickerStyle(.segmented).colorScheme(.dark)
                        switch tab {
                        case 0: DoFTool(); case 1: ExposureTool(); case 2: NDTool()
                        case 3: TimelapseTool(); default: StarTool()
                        }
                    }.padding(20)
                }.scrollContentBackground(.hidden)
            }
            .navigationTitle("Photo tools").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() }.tint(.white) } }
        }.preferredColorScheme(.dark)
    }
}

private struct DoFTool: View {
    @State private var focal = 24.0
    @State private var aperture = 8.0
    @State private var distance = 5.0
    var body: some View {
        let dof = PhotoMath.depthOfField(focal: focal, aperture: aperture, distance: distance)
        let h = PhotoMath.hyperfocal(focal: focal, aperture: aperture)
        ToolCard("Depth of field") {
            slider("Focal length", $focal, 10...200, "%.0f mm")
            slider("Aperture f/", $aperture, 1.4...22, "%.1f")
            slider("Focus distance", $distance, 0.5...100, "%.1f m")
            result("Hyperfocal", String(format: "%.2f m", h))
            result("In focus", String(format: "%.2f m → %@", dof.near, dof.far.isInfinite ? "∞" : String(format: "%.2f m", dof.far)))
        }
    }
}
private struct ExposureTool: View {
    @State private var base = 125.0   // base as 1/x shutter
    @State private var stops = 1.0
    var body: some View {
        let newT = PhotoMath.equivalentShutter(base: 1/base, stops: stops)
        ToolCard("Equivalent exposure") {
            slider("Base shutter 1/", $base, 1...8000, "%.0f")
            slider("Brighter by (stops)", $stops, -6...6, "%.0f")
            result("New shutter", fmtShutter(newT))
        }
    }
}
private struct NDTool: View {
    @State private var base = 125.0
    @State private var stops = 10.0
    var body: some View {
        let newT = PhotoMath.ndShutter(base: 1/base, stops: stops)
        ToolCard("ND filter") {
            slider("Base shutter 1/", $base, 1...8000, "%.0f")
            slider("ND (stops)", $stops, 1...20, "%.0f")
            result("Long exposure", fmtShutter(newT))
        }
    }
}
private struct TimelapseTool: View {
    @State private var minutes = 30.0
    @State private var interval = 3.0
    @State private var fps = 24.0
    var body: some View {
        let tl = PhotoMath.timelapse(durationSeconds: minutes*60, intervalSeconds: interval, fps: fps)
        ToolCard("Time-lapse") {
            slider("Shoot duration", $minutes, 1...240, "%.0f min")
            slider("Interval", $interval, 0.5...60, "%.1f s")
            slider("Output fps", $fps, 12...60, "%.0f")
            result("Frames", "\(tl.frames)")
            result("Clip length", String(format: "%.1f s", tl.clipSeconds))
        }
    }
}
private struct StarTool: View {
    @State private var focal = 24.0
    @State private var crop = 1.0
    var body: some View {
        let s = PhotoMath.maxStarShutter(focal: focal, cropFactor: crop)
        ToolCard("Star trails — max shutter") {
            slider("Focal length", $focal, 10...200, "%.0f mm")
            slider("Crop factor", $crop, 1...2, "%.1f")
            result("Max before trailing (500 rule)", String(format: "%.1f s", s))
        }
    }
}

private struct ToolCard<C: View>: View {
    let title: String; @ViewBuilder var content: C
    init(_ t: String, @ViewBuilder content: () -> C) { title = t; self.content = content() }
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.headline).foregroundStyle(.white)
            content
        }.glassCard()
    }
}
@ViewBuilder private func slider(_ label: String, _ v: Binding<Double>, _ range: ClosedRange<Double>, _ fmt: String) -> some View {
    VStack(alignment: .leading, spacing: 2) {
        HStack { Text(label).font(.subheadline).foregroundStyle(.white); Spacer()
            Text(String(format: fmt, v.wrappedValue)).font(.subheadline.monospacedDigit()).foregroundStyle(Theme.gold) }
        Slider(value: v, in: range).tint(Theme.gold)
    }
}
private func result(_ label: String, _ value: String) -> some View {
    HStack { Text(label).font(.subheadline).foregroundStyle(.white.opacity(0.8)); Spacer()
        Text(value).font(.headline.monospacedDigit()).foregroundStyle(.white) }
}
private func fmtShutter(_ s: Double) -> String {
    s >= 1 ? String(format: "%.1f s", s) : "1/\(Int((1/s).rounded())) s"
}
