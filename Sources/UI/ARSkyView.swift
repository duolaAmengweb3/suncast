import SwiftUI
import AVFoundation
import CoreLocation
import CoreMotion

/// Pro: live camera view with sun & moon markers floating at their real sky positions.
/// Uses compass heading + device pitch to place markers (device-only feature; the
/// planning numbers elsewhere don't depend on this).
struct ARSkyView: View {
    let place: PlaceSelection
    @Environment(\.dismiss) private var dismiss
    @StateObject private var heading = SkyHeading()

    private var sun: SolarEngine.Position {
        SolarEngine.position(date: .now, latitude: place.latitude, longitude: place.longitude)
    }
    private var moon: LunarEngine.Position {
        LunarEngine.position(date: .now, latitude: place.latitude, longitude: place.longitude)
    }

    var body: some View {
        ZStack {
            CameraPreview().ignoresSafeArea()
            GeometryReader { geo in
                if heading.available {
                    sunPath(geo: geo)
                    marker(geo: geo, az: sun.azimuth, alt: sun.altitude,
                           icon: "sun.max.fill", color: Theme.gold, label: "Sun \(Int(sun.altitude))°")
                    marker(geo: geo, az: moon.azimuth, alt: moon.altitude,
                           icon: "moon.fill", color: .white, label: "Moon \(Int(moon.altitude))°")
                } else {
                    VStack(spacing: 10) {
                        Image(systemName: "location.north.circle").font(.largeTitle)
                        Text("Move outdoors and allow compass access\nto see the sun & moon in the sky.")
                            .multilineTextAlignment(.center)
                    }.foregroundStyle(.white).frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            VStack {
                HStack {
                    Spacer()
                    Button { dismiss() } label: { Image(systemName: "xmark.circle.fill").font(.title) }
                        .tint(.white.opacity(0.9)).padding()
                }
                Spacer()
                if heading.available && heading.needsCalibration {
                    Button { heading.recalibrate() } label: {
                        Label("Compass off? Tap to recalibrate", systemImage: "location.north.circle")
                            .font(.subheadline.weight(.semibold)).foregroundStyle(.white)
                            .padding(.horizontal, 16).padding(.vertical, 10)
                            .background(.orange.opacity(0.85), in: Capsule())
                    }.padding(.bottom, 10)
                } else {
                    Text("Point your phone at the sky")
                        .font(.subheadline).foregroundStyle(.white)
                        .padding(.horizontal, 16).padding(.vertical, 8)
                        .background(.ultraThinMaterial, in: Capsule())
                }
                Color.clear.frame(height: 20)
            }
        }
        .onAppear { heading.start() }
        .onDisappear { heading.stop() }
    }

    private let hFOV = 60.0, vFOV = 46.0   // approximate phone camera field of view

    /// Screen position for a sky target, or nil if it's outside the current view.
    private func screenPoint(az: Double, alt: Double, in size: CGSize) -> CGPoint? {
        var dAz = az - heading.heading
        if dAz > 180 { dAz -= 360 }; if dAz < -180 { dAz += 360 }
        let dAlt = alt - heading.pitch
        guard abs(dAz) <= hFOV / 2 + 8, abs(dAlt) <= vFOV / 2 + 8 else { return nil }
        return CGPoint(x: size.width * (0.5 + dAz / hFOV), y: size.height * (0.5 - dAlt / vFOV))
    }

    /// The day's sun path projected into the camera: dotted arc + hourly dots.
    @ViewBuilder private func sunPath(geo: GeometryProxy) -> some View {
        let cal = Calendar.current
        let start = cal.startOfDay(for: .now)
        let pts: [CGPoint] = stride(from: 0, through: 1.0, by: 1.0/48.0).compactMap { f in
            let p = SolarEngine.position(date: start.addingTimeInterval(f*86400),
                                         latitude: place.latitude, longitude: place.longitude)
            return p.altitude > -2 ? screenPoint(az: p.azimuth, alt: p.altitude, in: geo.size) : nil
        }
        Path { path in
            if let f = pts.first { path.move(to: f); for c in pts.dropFirst() { path.addLine(to: c) } }
        }.stroke(Theme.gold.opacity(0.6), style: .init(lineWidth: 3, lineCap: .round, dash: [2, 6]))
    }

    @ViewBuilder private func marker(geo: GeometryProxy, az: Double, alt: Double,
                                     icon: String, color: Color, label: String) -> some View {
        if let pt = screenPoint(az: az, alt: alt, in: geo.size) {
            VStack(spacing: 4) {
                Image(systemName: icon).font(.system(size: 40)).foregroundStyle(color)
                    .shadow(color: color.opacity(0.8), radius: 12)
                Text(label).font(.caption.weight(.semibold)).foregroundStyle(.white)
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .background(.ultraThinMaterial, in: Capsule())
            }.position(pt)
        }
    }
}

@MainActor
final class SkyHeading: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published var heading: Double = 0
    @Published var pitch: Double = 0
    @Published var available = false
    @Published var accuracy: Double = -1   // degrees; <0 = invalid, larger = worse
    private let clm = CLLocationManager()
    private let motion = CMMotionManager()

    var needsCalibration: Bool { accuracy < 0 || accuracy > 25 }

    /// Manually restart the compass — triggers iOS to re-acquire (and show its calibration UI if needed).
    func recalibrate() {
        clm.stopUpdatingHeading()
        clm.startUpdatingHeading()
    }

    func start() {
        clm.delegate = self
        clm.headingFilter = 1
        if CLLocationManager.headingAvailable() {
            clm.startUpdatingHeading(); available = true
        }
        if motion.isDeviceMotionAvailable {
            motion.deviceMotionUpdateInterval = 0.1
            motion.startDeviceMotionUpdates(to: .main) { [weak self] m, _ in
                guard let m else { return }
                // pitch when holding phone up to the sky: map device attitude to elevation angle
                self?.pitch = (m.attitude.pitch * 180 / .pi) + 90
            }
        }
    }
    func stop() { clm.stopUpdatingHeading(); motion.stopDeviceMotionUpdates() }

    nonisolated func locationManager(_ m: CLLocationManager, didUpdateHeading newHeading: CLHeading) {
        let h = newHeading.trueHeading >= 0 ? newHeading.trueHeading : newHeading.magneticHeading
        let acc = newHeading.headingAccuracy
        Task { @MainActor in self.heading = h; self.accuracy = acc; self.available = true }
    }

    // Allow iOS to present its compass-calibration overlay (the figure-8) when accuracy is low.
    nonisolated func locationManagerShouldDisplayHeadingCalibration(_ m: CLLocationManager) -> Bool { true }
}

struct CameraPreview: UIViewRepresentable {
    func makeUIView(context: Context) -> PreviewView {
        let v = PreviewView(); v.start(); return v
    }
    func updateUIView(_ uiView: PreviewView, context: Context) {}

    final class PreviewView: UIView {
        private let session = AVCaptureSession()
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var previewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
        func start() {
            backgroundColor = .black
            guard let device = AVCaptureDevice.default(for: .video),
                  let input = try? AVCaptureDeviceInput(device: device),
                  session.canAddInput(input) else { return }
            session.addInput(input)
            previewLayer.session = session
            previewLayer.videoGravity = .resizeAspectFill
            DispatchQueue.global(qos: .userInitiated).async { [session] in session.startRunning() }
        }
    }
}
