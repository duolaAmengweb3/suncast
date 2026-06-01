import SwiftUI
import MapKit

/// Pro: a map with sunrise / sunset / current-sun direction lines from your spot —
/// plan exactly where the light falls and where to stand.
struct SunPathMapView: View {
    let place: PlaceSelection
    let date: Date
    @Environment(\.dismiss) private var dismiss

    private var origin: CLLocationCoordinate2D { .init(latitude: place.latitude, longitude: place.longitude) }
    private var events: SolarEngine.DayEvents {
        SolarEngine.events(date: date, latitude: place.latitude, longitude: place.longitude, timeZone: place.timeZone)
    }
    private var sunNow: SolarEngine.Position {
        SolarEngine.position(date: date, latitude: place.latitude, longitude: place.longitude)
    }

    var body: some View {
        NavigationStack {
            Map(initialPosition: .region(MKCoordinateRegion(center: origin,
                latitudinalMeters: 14000, longitudinalMeters: 14000))) {
                Marker(place.name, systemImage: "camera.fill", coordinate: origin).tint(.orange)
                if let az = events.sunriseAzimuth {
                    MapPolyline(coordinates: line(az)).stroke(.orange, lineWidth: 4)
                }
                if let az = events.sunsetAzimuth {
                    MapPolyline(coordinates: line(az)).stroke(.pink, lineWidth: 4)
                }
                if sunNow.altitude > 0 {
                    MapPolyline(coordinates: line(sunNow.azimuth)).stroke(Theme.gold, lineWidth: 5)
                }
            }
            .mapStyle(.standard(elevation: .realistic))
            .ignoresSafeArea(edges: .bottom)
            .overlay(alignment: .bottom) { legend }
            .navigationTitle("Sun path").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() } } }
        }
    }

    private var legend: some View {
        HStack(spacing: 16) {
            tag("Sunrise", .orange); tag("Sun now", Theme.gold); tag("Sunset", .pink)
        }.padding(10).background(.ultraThinMaterial, in: Capsule()).padding(.bottom, 12)
    }
    private func tag(_ t: String, _ c: Color) -> some View {
        HStack(spacing: 5) { Circle().fill(c).frame(width: 9, height: 9); Text(t).font(.caption) }
    }

    /// Two points: origin → destination ~6 km along the given compass bearing.
    private func line(_ bearing: Double) -> [CLLocationCoordinate2D] {
        [origin, destination(from: origin, bearing: bearing, meters: 6000)]
    }
    private func destination(from c: CLLocationCoordinate2D, bearing: Double, meters: Double) -> CLLocationCoordinate2D {
        let R = 6_371_000.0, d = meters / R, t = bearing.radians
        let lat1 = c.latitude.radians, lon1 = c.longitude.radians
        let lat2 = asin(sin(lat1) * cos(d) + cos(lat1) * sin(d) * cos(t))
        let lon2 = lon1 + atan2(sin(t) * sin(d) * cos(lat1), cos(d) - sin(lat1) * sin(lat2))
        return .init(latitude: lat2.degrees, longitude: lon2.degrees)
    }
}
