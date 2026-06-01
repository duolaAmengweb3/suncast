import SwiftUI
import SwiftData
import MapKit

struct LocationSearchView: View {
    let current: PlaceSelection
    let onSelect: (PlaceSelection) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @EnvironmentObject private var entitlement: EntitlementStore
    @Query(sort: \SkyLocation.sortIndex) private var saved: [SkyLocation]

    @State private var query = ""
    @State private var results: [MKMapItem] = []
    @State private var showPaywall = false

    var body: some View {
        NavigationStack {
            ZStack {
                AnimatedSky(altitude: 3)
                List {
                    Section {
                        Button { useCurrent() } label: {
                            Label("Use current location", systemImage: "location.fill")
                        }
                    }.listRowBackground(Color.white.opacity(0.08))

                    if !results.isEmpty {
                        Section("Search results") {
                            ForEach(results, id: \.self) { item in
                                Button { select(item) } label: {
                                    VStack(alignment: .leading) {
                                        Text(item.name ?? "—").foregroundStyle(.white)
                                        if let t = item.placemark.title {
                                            Text(t).font(.caption).foregroundStyle(.white.opacity(0.6))
                                        }
                                    }
                                }
                            }
                        }.listRowBackground(Color.white.opacity(0.08))
                    }

                    if !saved.isEmpty {
                        Section("Saved places") {
                            ForEach(saved) { loc in
                                Button { onSelect(sel(from: loc)); dismiss() } label: {
                                    Label(loc.name, systemImage: "mappin.circle.fill").foregroundStyle(.white)
                                }
                            }
                            .onDelete { idx in idx.map { saved[$0] }.forEach(context.delete) }
                        }.listRowBackground(Color.white.opacity(0.08))
                    }
                }
                .scrollContentBackground(.hidden)
            }
            .navigationTitle("Places").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() }.tint(.white) } }
            .searchable(text: $query, prompt: "Search a city or place")
            .onChange(of: query) { _, q in runSearch(q) }
            .sheet(isPresented: $showPaywall) { PaywallView().environmentObject(entitlement) }
        }
        .preferredColorScheme(.dark)
    }

    private func sel(from loc: SkyLocation) -> PlaceSelection {
        PlaceSelection(name: loc.name, latitude: loc.latitude, longitude: loc.longitude, timeZone: loc.timeZone)
    }

    private func useCurrent() {
        let svc = LocationService(); svc.request()
        onSelect(PlaceSelection(name: "Current Location",
                                latitude: current.latitude, longitude: current.longitude, timeZone: .current))
        dismiss()
    }

    private func runSearch(_ q: String) {
        guard q.count >= 2 else { results = []; return }
        let req = MKLocalSearch.Request(); req.naturalLanguageQuery = q
        MKLocalSearch(request: req).start { resp, _ in
            results = Array((resp?.mapItems ?? []).prefix(8))
        }
    }

    private func select(_ item: MKMapItem) {
        let pm = item.placemark
        let tz = pm.timeZone ?? TimeZone(identifier: SkyLocation.approxTimeZone(longitude: pm.coordinate.longitude))!
        let name = item.name ?? pm.locality ?? "Place"
        onSelect(PlaceSelection(name: name, latitude: pm.coordinate.latitude,
                                longitude: pm.coordinate.longitude, timeZone: tz))
        // Offer to save (Pro for >1)
        if entitlement.isUnlocked || saved.isEmpty {
            context.insert(SkyLocation(name: name, latitude: pm.coordinate.latitude,
                                       longitude: pm.coordinate.longitude,
                                       timeZoneIdentifier: tz.identifier, sortIndex: saved.count))
            try? context.save()
        }
        dismiss()
    }
}
