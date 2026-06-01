import Foundation
import CoreLocation

@MainActor
final class LocationService: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published var coordinate: CLLocationCoordinate2D?
    @Published var placeName: String = "Current Location"
    private let manager = CLLocationManager()

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
    }

    func request() {
        manager.requestWhenInUseAuthorization()
        manager.requestLocation()
    }

    func locationManagerDidChangeAuthorization(_ m: CLLocationManager) {
        if m.authorizationStatus == .authorizedWhenInUse || m.authorizationStatus == .authorizedAlways {
            m.requestLocation()
        }
    }

    func locationManager(_ m: CLLocationManager, didUpdateLocations locs: [CLLocation]) {
        guard let loc = locs.last else { return }
        coordinate = loc.coordinate
        Task { await reverseGeocode(loc) }
    }

    func locationManager(_ m: CLLocationManager, didFailWithError error: Error) { }

    private func reverseGeocode(_ loc: CLLocation) async {
        if let p = try? await CLGeocoder().reverseGeocodeLocation(loc).first {
            placeName = p.locality ?? p.administrativeArea ?? p.country ?? "Current Location"
        }
    }
}
