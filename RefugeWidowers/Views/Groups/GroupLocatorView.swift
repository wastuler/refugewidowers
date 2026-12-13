import SwiftUI
import MapKit
import CoreLocation

@Observable
final class LocationProvider: NSObject, CLLocationManagerDelegate {
    var location: CLLocation?
    var status: CLAuthorizationStatus = .notDetermined

    @ObservationIgnored private let manager = CLLocationManager()

    override init() {
        super.init()
        status = manager.authorizationStatus
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
    }

    func request() {
        switch manager.authorizationStatus {
        case .notDetermined: manager.requestWhenInUseAuthorization()
        case .authorizedAlways, .authorizedWhenInUse: manager.requestLocation()
        default: break
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        status = manager.authorizationStatus
        if status == .authorizedWhenInUse || status == .authorizedAlways {
            manager.requestLocation()
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        location = locations.last
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        print("Location error: \(error.localizedDescription)")
    }
}

struct GroupLocatorView: View {
    @State private var locator = LocationProvider()
    @State private var position: MapCameraPosition = .region(
        MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: 34.3, longitude: -84.3),
                           latitudinalMeters: 1_100_000, longitudinalMeters: 1_100_000))
    @State private var selectedID: String?
    @State private var detailGroup: LocalGroup?
    @State private var searchText = ""
    @State private var searchPoint: CLLocation?
    @State private var searchPlaceName: String?
    @State private var searchError: String?

    private var referencePoint: CLLocation? { searchPoint ?? locator.location }

    private var sortedGroups: [LocalGroup] {
        guard let ref = referencePoint else {
            return SeedData.groups.sorted { $0.state == $1.state ? $0.city < $1.city : $0.state < $1.state }
        }
        return SeedData.groups.sorted { $0.location.distance(from: ref) < $1.location.distance(from: ref) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                searchBar

                Map(position: $position, selection: $selectedID) {
                    ForEach(SeedData.groups) { group in
                        Marker(group.name, image: "RefugeMark", coordinate: group.coordinate)
                            .tint(Theme.accent)
                            .tag(group.id)
                    }
                    UserAnnotation()
                }
                .mapStyle(.hybrid(elevation: .realistic))
                .mapControls { MapCompass() }
                .frame(height: 320)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Theme.text.opacity(0.15)))

                if let searchError {
                    Text(searchError).font(.caption).foregroundStyle(Theme.destructive)
                }

                SectionHeader(referencePoint == nil ? "All Groups" : "Nearest to \(searchPlaceName ?? "You")",
                              subtitle: "Tap a group to see when and where they meet")

                ForEach(sortedGroups) { group in
                    Button { detailGroup = group } label: { GroupRow(group: group, reference: referencePoint) }
                        .buttonStyle(.plain)
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("No Group Nearby?").font(Theme.heading(18))
                    Text("Many groups start with one man willing to host. Reach out and we'll help you get one going.")
                        .font(.subheadline).foregroundStyle(Theme.secondaryText)
                    Link("Start a Group", destination: SeedData.Links.contact)
                        .buttonStyle(SecondaryButtonStyle())
                }
                .cardStyle(fill: Theme.highlight.opacity(0.45))

                Text("Groups shown are sample listings for this build.")
                    .font(.caption2).foregroundStyle(Theme.tertiaryText)
            }
            .padding()
        }
        .appScreen()
        .navigationTitle("Groups")
        .onChange(of: selectedID) { _, newValue in
            guard let newValue else { return }
            detailGroup = SeedData.groups.first { $0.id == newValue }
            selectedID = nil
        }
        .onChange(of: locator.location) { _, newValue in
            guard searchPoint == nil, let newValue else { return }
            recenter(on: newValue.coordinate)
        }
        .sheet(item: $detailGroup) { group in
            GroupDetailSheet(group: group, reference: referencePoint)
                .presentationDetents([.medium, .large])
        }
    }

    private var searchBar: some View {
        HStack(spacing: 10) {
            HStack {
                Image(systemName: "magnifyingglass").foregroundStyle(Theme.secondaryText)
                TextField("City, state or ZIP", text: $searchText)
                    .textInputAutocapitalization(.words)
                    .submitLabel(.search)
                    .onSubmit { Task { await search() } }
                if !searchText.isEmpty {
                    Button {
                        searchText = ""
                        searchPoint = nil
                        searchPlaceName = nil
                        searchError = nil
                    } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(Theme.secondaryText) }
                }
            }
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 10).fill(Theme.card))

            Button {
                searchPoint = nil
                searchPlaceName = nil
                locator.request()
                if let loc = locator.location { recenter(on: loc.coordinate) }
            } label: {
                Image(systemName: "location.fill")
                    .font(.headline)
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Theme.accent))
                    .foregroundStyle(Theme.onAccent)
            }
            .accessibilityLabel("Use my location")
        }
    }

    @MainActor
    private func search() async {
        let query = searchText.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return }
        searchError = nil
        do {
            let placemarks = try await CLGeocoder().geocodeAddressString(query)
            guard let place = placemarks.first, let loc = place.location else {
                searchError = "Couldn't find that place."
                return
            }
            searchPoint = loc
            searchPlaceName = place.locality ?? place.postalCode ?? query
            recenter(on: loc.coordinate)
        } catch {
            searchError = "Couldn't find that place. Try a city and state."
        }
    }

    private func recenter(on coordinate: CLLocationCoordinate2D) {
        withAnimation {
            position = .region(MKCoordinateRegion(center: coordinate,
                                                  latitudinalMeters: 450_000, longitudinalMeters: 450_000))
        }
    }
}

struct GroupRow: View {
    let group: LocalGroup
    let reference: CLLocation?

    var body: some View {
        HStack(spacing: 14) {
            Image("RefugeMark")
                .renderingMode(.template)
                .resizable()
                .scaledToFit()
                .frame(width: 30, height: 30)
                .foregroundStyle(Theme.accent)
                .frame(width: 44, height: 44)
                .background(Circle().fill(Theme.highlight.opacity(0.5)))
            VStack(alignment: .leading, spacing: 3) {
                Text(group.name).font(.headline)
                Text("\(group.city), \(group.state)").font(.subheadline).foregroundStyle(Theme.secondaryText)
                Text(group.meets).font(.caption).foregroundStyle(Theme.secondaryText)
            }
            Spacer()
            if let reference {
                Text(milesText(group.location.distance(from: reference)))
                    .font(Theme.label(13))
                    .foregroundStyle(Theme.accent)
            }
        }
        .cardStyle(padding: 12)
    }
}

func milesText(_ meters: CLLocationDistance) -> String {
    let miles = meters / 1609.34
    return miles < 10 ? String(format: "%.1f MI", miles) : "\(Int(miles.rounded())) MI"
}

struct GroupDetailSheet: View {
    let group: LocalGroup
    let reference: CLLocation?

    private var mapsURL: URL? {
        URL(string: "http://maps.apple.com/?ll=\(group.latitude),\(group.longitude)&q=\(group.name.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "")")
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    PatchBadge(text: "Local Group", icon: "flame.fill")
                    if group.isSample { PatchBadge(text: "Sample", color: Theme.tertiaryText) }
                    Spacer()
                    if let reference {
                        Text(milesText(group.location.distance(from: reference))).font(Theme.label(14)).foregroundStyle(Theme.accent)
                    }
                }
                Text(group.name).font(Theme.heading(28))
                VStack(alignment: .leading, spacing: 10) {
                    InfoRow(icon: "mappin.and.ellipse", text: "\(group.venue) · \(group.city), \(group.state)")
                    InfoRow(icon: "clock.fill", text: group.meets)
                    InfoRow(icon: "person.fill", text: "Led by \(group.leader)")
                    InfoRow(icon: "scope", text: group.focus)
                }
                .cardStyle()

                Link(destination: SeedData.Links.contact) { Label("Ask to Join", systemImage: "hand.wave.fill") }
                    .buttonStyle(PrimaryButtonStyle())
                if let mapsURL {
                    Link(destination: mapsURL) { Label("Directions", systemImage: "car.fill") }
                        .buttonStyle(SecondaryButtonStyle())
                }
            }
            .padding()
        }
        .appScreen()
    }
}
