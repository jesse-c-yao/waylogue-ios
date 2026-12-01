import MapKit
import SwiftUI
import WaylogueData
import WaylogueGlobe

struct CountryMapView: View {
    private enum MapMode {
        case cities
        case regions
    }

    @EnvironmentObject private var model: AppModel
    @State private var cameraPosition: MapCameraPosition
    @State private var mapMode = MapMode.cities

    let country: GlobeCountry

    private let languageCode = AppCopyProvider.currentLanguageCode

    private var countryName: String {
        country.displayName(languageCode: languageCode)
    }

    private var journeys: [Journey] {
        model.journeys.filter { $0.countryCode == country.id }
    }

    init(country: GlobeCountry) {
        self.country = country
        _cameraPosition = State(
            initialValue: .region(
                MKCoordinateRegion(
                    center: CLLocationCoordinate2D(
                        latitude: country.centerLatitude,
                        longitude: country.centerLongitude
                    ),
                    span: MKCoordinateSpan(
                        latitudeDelta: 3.8,
                        longitudeDelta: 3.8
                    )
                )
            )
        )
    }

    var body: some View {
        Map(position: $cameraPosition) {
            ForEach(journeys) { journey in
                if let coordinate = coordinate(for: journey) {
                    Marker(
                        journey.title,
                        coordinate: coordinate
                    )
                    .tint(AppTheme.accent)
                }
            }
        }
        .mapStyle(
            .standard(
                elevation: mapMode == .cities ? .realistic : .flat
            )
        )
        .mapControls {
            MapCompass()
            MapScaleView()
        }
        .onMapCameraChange(frequency: .continuous) { context in
            let nextMode: MapMode = context.region.span.latitudeDelta >= 7
                ? .regions
                : .cities

            if nextMode != mapMode {
                withAnimation(.easeInOut(duration: 0.2)) {
                    mapMode = nextMode
                }
            }
        }
        .overlay(alignment: .top) {
            modeBadge
                .padding(.top, 14)
                .allowsHitTesting(false)
        }
        .safeAreaInset(edge: .bottom) {
            countrySummary
        }
        .navigationTitle(countryName)
        .navigationBarTitleDisplayMode(.inline)
        .ignoresSafeArea(edges: .bottom)
    }

    private var modeBadge: some View {
        Label(
            mapMode == .cities
                ? localized("Cities", "城市")
                : localized("Regions", "省份 / 地区"),
            systemImage: mapMode == .cities
                ? "building.2"
                : "map"
        )
        .font(.caption.weight(.semibold))
        .foregroundStyle(AppTheme.primaryText)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.ultraThinMaterial)
        .clipShape(Capsule())
        .allowsHitTesting(false)
    }

    private var countrySummary: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(countryName)
                        .font(.headline)
                        .foregroundStyle(AppTheme.primaryText)

                    Text(countryStatus)
                        .font(.caption)
                        .foregroundStyle(AppTheme.secondaryText)
                }

                Spacer()

                Text(
                    localized(
                        "Zoom out for regions",
                        "缩小查看地区"
                    )
                )
                .font(.caption2)
                .foregroundStyle(AppTheme.secondaryText)
            }

            if journeys.isEmpty {
                Text(localized("No journeys here yet.", "这里还没有旅程。"))
                    .font(.footnote)
                    .foregroundStyle(AppTheme.secondaryText)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(journeys) { journey in
                            NavigationLink {
                                JourneyDetailView(journeyID: journey.id)
                            } label: {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(journey.title)
                                        .font(.subheadline.weight(.semibold))
                                        .lineLimit(1)
                                    Text(journey.destination)
                                        .font(.caption2)
                                        .lineLimit(1)
                                }
                                .foregroundStyle(AppTheme.primaryText)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 9)
                                .background(AppTheme.background.opacity(0.78))
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
        .padding(14)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .padding(.horizontal, 14)
        .padding(.bottom, 12)
    }

    private var countryStatus: String {
        if country.id == "CHN" {
            return localized("Home country", "家乡")
        }

        if journeys.isEmpty {
            return localized("Not visited", "尚未到访")
        }

        return localized(
            "\(journeys.count) journeys",
            "\(journeys.count) 段旅程"
        )
    }

    private func coordinate(
        for journey: Journey
    ) -> CLLocationCoordinate2D? {
        guard let latitude = journey.latitude,
              let longitude = journey.longitude else {
            return nil
        }

        return CLLocationCoordinate2D(
            latitude: latitude,
            longitude: longitude
        )
    }

    private func localized(_ english: String, _ chinese: String) -> String {
        languageCode == "zh" ? chinese : english
    }
}
