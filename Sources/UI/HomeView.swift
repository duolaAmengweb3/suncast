import SwiftUI
import SwiftData
import WidgetKit

struct PlaceSelection: Equatable {
    var name: String
    var latitude: Double
    var longitude: Double
    var timeZone: TimeZone
}

struct HomeView: View {
    @Bindable var settings: AppSettings
    @EnvironmentObject private var entitlement: EntitlementStore
    @StateObject private var location = LocationService()

    @State private var place: PlaceSelection?
    @State private var date: Date = .now
    @State private var showLocations = false
    @State private var showMoon = false
    @State private var showMap = false
    @State private var showAR = false
    @State private var showSettings = false
    @State private var showPaywall = false
    @State private var showPlanner = false
    @State private var showMilkyWay = false
    @State private var showTools = false
    @State private var shareText: ShareItem?

    private var current: PlaceSelection {
        place ?? PlaceSelection(name: location.placeName,
                                latitude: location.coordinate?.latitude ?? 37.7749,
                                longitude: location.coordinate?.longitude ?? -122.4194,
                                timeZone: .current)
    }
    private var events: SolarEngine.DayEvents {
        SolarEngine.events(date: date, latitude: current.latitude,
                           longitude: current.longitude, timeZone: current.timeZone)
    }
    private var isToday: Bool {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = current.timeZone
        return cal.isDate(date, inSameDayAs: .now)
    }
    private var effectiveInstant: Date { isToday ? .now : events.solarNoon }
    private var screenshotMode: Bool { ProcessInfo.processInfo.arguments.contains("--screenshots") }
    /// In screenshot/marketing mode we render the warm golden-hour moment so the app's
    /// identity shows; the live app always uses the real current instant.
    private var displayInstant: Date {
        if screenshotMode, let g = events.eveningGoldenHour { return g.start.addingTimeInterval(360) }
        return effectiveInstant
    }
    private var refNow: Date { screenshotMode ? displayInstant : .now }
    private var sunNow: SolarEngine.Position {
        SolarEngine.position(date: displayInstant, latitude: current.latitude, longitude: current.longitude)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AnimatedSky(altitude: sunNow.altitude)
                ScrollView {
                    VStack(spacing: 18) {
                        header
                        heroMoment
                        SunArcView(date: displayInstant, latitude: current.latitude,
                                   longitude: current.longitude, timeZone: current.timeZone,
                                   showReferences: settings.showReferenceArcs)
                            .frame(height: 230)
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel("Sun path for \(current.name). Sun is at \(Int(sunNow.altitude.rounded())) degrees altitude, toward \(SunFormat.compass(sunNow.azimuth)).")
                        nowCard
                        dateControl
                        lightWindowsCard
                        twilightCard
                        exploreGallery
                        reminderCard
                        shareButton
                        footer
                    }.padding(20)
                }
                .scrollContentBackground(.hidden)
            }
            .navigationTitle("").toolbarBackground(.hidden, for: .navigationBar)
            .toolbar { toolbarContent }
            .sheet(isPresented: $showLocations) {
                LocationSearchView(current: current) { sel in place = sel; date = .now }
                    .environmentObject(entitlement)
            }
            .sheet(isPresented: $showMoon) { MoonView(place: current, date: date) }
            .sheet(isPresented: $showMap) { SunPathMapView(place: current, date: effectiveInstant) }
            .sheet(isPresented: $showPlanner) { PlannerView(place: current, date: effectiveInstant) }
            .sheet(isPresented: $showMilkyWay) { MilkyWayView(place: current, date: effectiveInstant) }
            .sheet(isPresented: $showTools) { ToolsView() }
            .fullScreenCover(isPresented: $showAR) { ARSkyView(place: current) }
            .sheet(isPresented: $showSettings) { SettingsView(settings: settings, showPaywall: $showPaywall) }
            .sheet(isPresented: $showPaywall) { PaywallView().environmentObject(entitlement) }
            .sheet(item: $shareText) { ShareSheet(items: [$0.text]) }
            .task { await start() }
            .onChange(of: location.coordinate?.latitude) { _, _ in publishSnapshot() }
            .onChange(of: settings.goldenHourReminder) { _, _ in scheduleReminders() }
            .onChange(of: settings.blueHourReminder) { _, _ in scheduleReminders() }
            .onChange(of: settings.fullMoonReminder) { _, _ in scheduleReminders() }
            .onChange(of: settings.solsticeReminder) { _, _ in scheduleReminders() }
            .onAppear { screenshotDeepLink() }
        }
    }

    // MARK: sections

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 3) {
                Label(current.name, systemImage: "location.fill")
                    .font(.title3.weight(.semibold)).foregroundStyle(.white)
                Text(date, format: .dateTime.weekday(.wide).month().day())
                    .font(.subheadline).foregroundStyle(.white.opacity(0.7)).textCase(.uppercase).tracking(0.5)
            }
            Spacer()
        }.padding(.top, 4)
    }

    /// Big cinematic hero — the next/active golden hour with huge rounded numerals.
    private var heroMoment: some View {
        let g = events.eveningGoldenHour
        let active = isToday && g.map { $0.contains(refNow) } ?? false
        let upcoming = isToday && g.map { refNow < $0.start } ?? false
        let time = active ? g?.end : g?.start
        return VStack(spacing: 6) {
            Text(active ? "GOLDEN HOUR NOW" : "GOLDEN HOUR")
                .font(.subheadline.weight(.bold)).tracking(3).foregroundStyle(Theme.gold)
            Text(SunFormat.time(time, tz: current.timeZone))
                .font(.display(68)).foregroundStyle(.white)
                .shadow(color: Theme.amber.opacity(0.5), radius: 16, y: 4)
                .contentTransition(.numericText())
            Text(subtitle(active: active, upcoming: upcoming, g: g))
                .font(.callout.weight(.medium)).foregroundStyle(.white.opacity(0.85))
        }
    }
    private func subtitle(active: Bool, upcoming: Bool, g: DateInterval?) -> String {
        guard let g else { return "—" }
        if active { return "ends in \(countdown(to: g.end))" }
        if upcoming { return "starts in \(countdown(to: g.start))" }
        return "\(SunFormat.range(g, tz: current.timeZone))"
    }
    private func countdown(to date: Date) -> String {
        let s = max(0, Int(date.timeIntervalSince(refNow))); let h = s/3600, m = (s%3600)/60
        return h > 0 ? "\(h)h \(m)m" : "\(m)m"
    }

    private var nowCard: some View {
        HStack(spacing: 0) {
            metric(isToday ? "SUN NOW" : "AT NOON", "\(Int(sunNow.altitude.rounded()))°", "altitude")
            divider
            metric("DIRECTION", SunFormat.compass(sunNow.azimuth), "\(Int(sunNow.azimuth.rounded()))°")
            divider
            metric("DAY LENGTH", SunFormat.duration(events.dayLength), "of light")
        }.glassCard(16)
    }
    private var divider: some View { Rectangle().fill(.white.opacity(0.2)).frame(width: 1, height: 40) }
    private func metric(_ t: String, _ v: String, _ sub: String) -> some View {
        VStack(spacing: 2) {
            Text(t).font(.caption2.weight(.semibold)).tracking(1).foregroundStyle(.white.opacity(0.65))
            Text(v).font(.system(.title2, design: .rounded).weight(.bold)).foregroundStyle(.white)
            Text(sub).font(.caption2).foregroundStyle(.white.opacity(0.6))
        }.frame(maxWidth: .infinity)
    }

    private var dateControl: some View {
        HStack {
            Button { shift(-1) } label: { Image(systemName: "chevron.left").padding(8) }
            Spacer()
            DatePicker("", selection: $date, displayedComponents: .date)
                .labelsHidden().datePickerStyle(.compact).colorScheme(.dark)
            Button("Today") { date = .now }.font(.subheadline.weight(.semibold))
                .disabled(isToday).opacity(isToday ? 0.4 : 1)
            Spacer()
            Button { shift(1) } label: { Image(systemName: "chevron.right").padding(8) }
        }.tint(.white).foregroundStyle(.white).glassCard(10)
    }
    private func shift(_ days: Int) {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = current.timeZone
        date = cal.date(byAdding: .day, value: days, to: date) ?? date
    }

    private var lightWindowsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Today's light", systemImage: "sun.max.fill").font(.headline).foregroundStyle(.white)
            windowRow("Sunrise", SunFormat.time(events.sunrise, tz: current.timeZone),
                      bearing: events.sunriseAzimuth, color: .orange)
            windowRow("Golden hour (AM)", SunFormat.range(events.morningGoldenHour, tz: current.timeZone), color: Theme.gold)
            windowRow("Golden hour (PM)", SunFormat.range(events.eveningGoldenHour, tz: current.timeZone), color: Theme.gold)
            windowRow("Blue hour (PM)", SunFormat.range(events.eveningBlueHour, tz: current.timeZone), color: Theme.blueHour)
            windowRow("Sunset", SunFormat.time(events.sunset, tz: current.timeZone),
                      bearing: events.sunsetAzimuth, color: .pink)
        }.glassCard()
    }
    private func windowRow(_ title: String, _ value: String, bearing: Double? = nil, color: Color) -> some View {
        HStack {
            Circle().fill(color).frame(width: 8, height: 8)
            Text(title).font(.subheadline).foregroundStyle(.white)
            Spacer()
            VStack(alignment: .trailing, spacing: 0) {
                Text(value).font(.subheadline.weight(.semibold).monospacedDigit()).foregroundStyle(.white)
                if let b = bearing {
                    Text("\(SunFormat.compass(b)) · \(Int(b.rounded()))°")
                        .font(.caption2).foregroundStyle(.white.opacity(0.6))
                }
            }
        }
    }

    private var twilightCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Twilight", systemImage: "moon.stars").font(.subheadline.weight(.semibold)).foregroundStyle(.white)
            HStack {
                twilight("Civil", events.civilDawn, events.civilDusk)
                twilight("Nautical", events.nauticalDawn, events.nauticalDusk)
                twilight("Astro", events.astronomicalDawn, events.astronomicalDusk)
            }
        }.glassCard(14)
    }
    private func twilight(_ t: String, _ dawn: Date?, _ dusk: Date?) -> some View {
        VStack(spacing: 2) {
            Text(t).font(.caption2.weight(.semibold)).foregroundStyle(.white.opacity(0.65))
            Text(SunFormat.time(dusk, tz: current.timeZone)).font(.caption.weight(.semibold).monospacedDigit())
                .foregroundStyle(.white)
        }.frame(maxWidth: .infinity)
    }

    private var reminderCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Toggle(isOn: $settings.goldenHourReminder) {
                Label("Golden hour reminder", systemImage: "bell.badge")
                    .font(.subheadline.weight(.semibold)).foregroundStyle(.white)
            }.tint(Theme.gold)
            if settings.goldenHourReminder {
                Text("We'll remind you \(settings.reminderLeadMinutes) min before golden hour.")
                    .font(.caption).foregroundStyle(.white.opacity(0.7))
            }
            if isToday, let g = events.eveningGoldenHour, g.end > .now {
                Button {
                    if LiveActivityManager.isRunning { LiveActivityManager.end() }
                    else { LiveActivityManager.start(locationName: current.name, golden: g) }
                } label: {
                    Label(LiveActivityManager.isRunning ? "Stop countdown" : "Start golden hour countdown",
                          systemImage: "timer")
                        .font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity).padding(.vertical, 2)
                }.buttonStyle(.bordered).tint(.white).foregroundStyle(.white)
            }
        }.glassCard(14)
    }

    // The feature launchpad — every signature tool surfaced as a designed card.
    private var exploreGallery: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("EXPLORE").font(.caption.weight(.bold)).tracking(2.5).foregroundStyle(.white.opacity(0.7))
                Spacer()
                if !entitlement.isUnlocked {
                    Text("PRO").font(.caption2.weight(.heavy)).tracking(1)
                        .foregroundStyle(Theme.gold)
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(Theme.gold.opacity(0.16), in: Capsule())
                }
            }
            // non-lazy 2-column grid (all cards always in the hierarchy)
            VStack(spacing: 12) {
                HStack(spacing: 12) {
                    featureCard("sparkles", "Milky Way", "Galactic core & season", id: "openMilkyWay") { showMilkyWay = true }
                    featureCard("camera.viewfinder", "AR Sky", "Sun & moon in your camera", id: "openAR") { showAR = true }
                }
                HStack(spacing: 12) {
                    featureCard("map.fill", "Sun Map", "Light direction on a map", id: "openMap") { showMap = true }
                    featureCard("moon.stars.fill", "Moon", "Phase, rise & direction", id: "openMoon") { showMoon = true }
                }
                HStack(spacing: 12) {
                    featureCard("calendar.badge.clock", "Plan a Shoot", "Best days & shadows", id: "openPlanner") { showPlanner = true }
                    featureCard("slider.horizontal.3", "Photo Tools", "DoF · ND · time-lapse", id: "openTools") { showTools = true }
                }
            }
        }
    }

    private func featureCard(_ icon: String, _ title: String, _ sub: String, id: String, _ action: @escaping () -> Void) -> some View {
        Button { gate(action) } label: {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top) {
                    Image(systemName: icon).font(.title2).foregroundStyle(Theme.gold)
                        .shadow(color: Theme.gold.opacity(0.5), radius: 8)
                    Spacer()
                    if !entitlement.isUnlocked {
                        Image(systemName: "lock.fill").font(.caption2).foregroundStyle(.white.opacity(0.45))
                    }
                }
                Spacer(minLength: 16)
                Text(title).font(.callout.weight(.semibold)).foregroundStyle(.white)
                Text(sub).font(.caption2).foregroundStyle(.white.opacity(0.65)).lineLimit(1).minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity, minHeight: 104, alignment: .leading)
            .glassCard(15)
        }.accessibilityIdentifier(id)
    }

    private var footer: some View {
        Text("Every time calculated on-device · Fully offline · No subscription")
            .font(.caption2).foregroundStyle(.white.opacity(0.5))
            .multilineTextAlignment(.center).frame(maxWidth: .infinity).padding(.top, 4)
    }

    private var shareButton: some View {
        Button {
            shareText = ShareItem(text: shareSentence())
        } label: {
            Label("Share today's light", systemImage: "square.and.arrow.up")
                .font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity).padding(.vertical, 4)
        }.buttonStyle(.bordered).tint(.white).foregroundStyle(.white)
    }

    @ToolbarContentBuilder private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Button { showLocations = true } label: { Image(systemName: "mappin.and.ellipse") }
                .tint(.white).accessibilityIdentifier("openLocations")
        }
        ToolbarItem(placement: .topBarTrailing) {
            Button { showSettings = true } label: { Image(systemName: "gearshape") }
                .tint(.white).accessibilityIdentifier("openSettings")
        }
    }

    // MARK: logic

    private func gate(_ action: () -> Void) {
        if entitlement.isUnlocked { action() } else { showPaywall = true }
    }

    private func start() async {
        if ProcessInfo.processInfo.arguments.contains("--screenshots") {
            place = PlaceSelection(name: "Santorini", latitude: 36.393, longitude: 25.461,
                                   timeZone: TimeZone(identifier: "Europe/Athens")!)
            return
        }
        location.request()
        scheduleReminders()
        publishSnapshot()
    }

    private func scheduleReminders() {
        guard !ProcessInfo.processInfo.arguments.contains("--screenshots") else { return }
        Task {
            let wantsAny = settings.goldenHourReminder || settings.blueHourReminder
                        || settings.fullMoonReminder || settings.solsticeReminder
            guard wantsAny, await NotificationService.requestAuth() else {
                NotificationService.remove(ids: ["golden", "blue", "fullmoon", "solstice"]); return
            }
            if settings.goldenHourReminder || settings.blueHourReminder {
                let todayEvents = SolarEngine.events(date: .now, latitude: current.latitude,
                                                     longitude: current.longitude, timeZone: current.timeZone)
                NotificationService.reschedule(events: todayEvents, leadMinutes: settings.reminderLeadMinutes,
                                               golden: settings.goldenHourReminder, blue: settings.blueHourReminder,
                                               place: current.name)
            } else { NotificationService.remove(ids: ["golden", "blue"]) }
            NotificationService.scheduleSkyEvents(fullMoon: settings.fullMoonReminder, solstice: settings.solsticeReminder)
        }
    }

    private func publishSnapshot() {
        let e = SolarEngine.events(date: .now, latitude: current.latitude,
                                   longitude: current.longitude, timeZone: current.timeZone)
        let p = SolarEngine.position(date: .now, latitude: current.latitude, longitude: current.longitude)
        SharedStore.save(SunSnapshot(locationName: current.name,
                                     goldenStart: e.eveningGoldenHour?.start, goldenEnd: e.eveningGoldenHour?.end,
                                     sunset: e.sunset, sunAzimuth: p.azimuth, sunAltitude: p.altitude, updatedAt: .now))
        WidgetCenter.shared.reloadAllTimelines()
    }

    private func shareSentence() -> String {
        let g = SunFormat.range(events.eveningGoldenHour, tz: current.timeZone)
        let ss = SunFormat.time(events.sunset, tz: current.timeZone)
        let dir = events.sunsetAzimuth.map { SunFormat.compass($0) } ?? "—"
        return "☀️ Golden hour in \(current.name): \(g). Sunset \(ss) to the \(dir). — via Suncast"
    }

    private func screenshotDeepLink() {
        let a = ProcessInfo.processInfo.arguments
        if let i = a.firstIndex(of: "--screen"), i + 1 < a.count {
            switch a[i + 1] {
            case "moon": showMoon = true
            case "map": showMap = true
            case "planner": showPlanner = true
            case "milkyway": showMilkyWay = true
            case "tools": showTools = true
            case "locations": showLocations = true
            case "paywall": showPaywall = true
            default: break
            }
        }
    }
}

struct ShareItem: Identifiable { let id = UUID(); let text: String }
struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ c: UIActivityViewController, context: Context) {}
}
