import MapboxMaps
import SwiftUI
import WaylogueData
import WaylogueGeography

struct EarthView: View {
    private let copy = AppCopyProvider.current.waylogue

    @EnvironmentObject private var model: AppModel
    @State private var zoomPercent = 100.0
    @State private var viewport: Viewport = .camera(
        center: CLLocationCoordinate2D(latitude: 30, longitude: 105),
        zoom: 1.65,
        bearing: 0,
        pitch: 0
    )
    @State private var selectedCountry: AtlasCountry?
    @State private var selectedJourney: Journey?

    private let homeCountryCode = "CHN"

    private var visitedCountryCodes: Set<String> {
        Set(model.journeys.compactMap(\.countryCode))
            .subtracting([homeCountryCode])
    }

    private var mapJourneys: [JourneyMapPin] {
        model.journeys.compactMap { journey in
            guard let latitude = journey.latitude,
                  let longitude = journey.longitude else {
                return nil
            }

            return JourneyMapPin(
                journey: journey,
                coordinate: CLLocationCoordinate2D(
                    latitude: latitude,
                    longitude: longitude
                )
            )
        }
    }

    private var hasMapboxToken: Bool {
        guard let token = Bundle.main.object(forInfoDictionaryKey: "MBXAccessToken") as? String else {
            return false
        }
        return !token.isEmpty && !token.hasPrefix("$(") && token != "pk.your_public_token_here"
    }

    var body: some View {
        ZStack(alignment: .top) {
            if hasMapboxToken {
                map
                    .ignoresSafeArea(edges: .bottom)
            } else {
                missingTokenView
            }

            VStack(spacing: 8) {
                zoomControl
                journeyLegend
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)

            if model.journeys.isEmpty {
                VStack {
                    Spacer()
                    Text(copy.home.journeyEmpty)
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(AppTheme.secondaryText)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)
                        .padding(.bottom, 26)
                }
                .allowsHitTesting(false)
            }
        }
        .background(AppTheme.background.ignoresSafeArea())
        .navigationDestination(item: $selectedCountry) { country in
            CountryMapView(country: country)
        }
        .navigationDestination(item: $selectedJourney) { journey in
            JourneyDetailView(journeyID: journey.id)
        }
    }

    private var map: some View {
        Map(viewport: $viewport) {
            StyleProjection(name: .globe)

            if !visitedCountryCodes.isEmpty {
                GeoJSONSource(id: "waylogue-visited-countries")
                    .data(.string(CountryAtlas.countryOverlayGeoJSON(for: visitedCountryCodes)))

                FillLayer(
                    id: "waylogue-visited-country-fill",
                    source: "waylogue-visited-countries"
                )
                .fillColor(StyleColor(red: 49, green: 190, blue: 158, alpha: 1)!)
                .fillOpacity(0.24)
                .slot(.middle)
            }

            GeoJSONSource(id: "waylogue-home-country")
                .data(.string(CountryAtlas.countryOverlayGeoJSON(for: [homeCountryCode])))

            FillLayer(id: "waylogue-home-country-fill", source: "waylogue-home-country")
                .fillColor(StyleColor(red: 243, green: 172, blue: 79, alpha: 1)!)
                .fillOpacity(0.28)
                .slot(.middle)

            ForEvery(mapJourneys) { pin in
                MapViewAnnotation(coordinate: pin.coordinate) {
                    Button {
                        selectedJourney = pin.journey
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "flag.fill")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(.white)
                            Text(pin.journey.destination)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(AppTheme.accent, in: Capsule())
                        .overlay(Capsule().stroke(.white.opacity(0.88), lineWidth: 1))
                        .shadow(color: .black.opacity(0.28), radius: 5, y: 2)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(pin.journey.title)
                }
            }

            TapInteraction { context in
                guard let country = CountryAtlas.country(
                    latitude: context.coordinate.latitude,
                    longitude: context.coordinate.longitude
                ) else {
                    return false
                }
                selectedCountry = country
                return true
            }
        }
        .mapStyle(.standard)
    }

    private var missingTokenView: some View {
        ContentUnavailableView {
            Label("Mapbox access token required", systemImage: "globe.americas.fill")
        } description: {
            Text("Set MAPBOX_PUBLIC_TOKEN in the Waylogue target build settings to load the globe.")
        }
        .foregroundStyle(AppTheme.primaryText)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(AppTheme.background)
    }

    private var zoomControl: some View {
        HStack(spacing: 12) {
            Text(copy.home.zoom)
                .font(.caption.weight(.semibold))
                .foregroundStyle(AppTheme.secondaryText)

            Slider(value: Binding(
                get: { zoomPercent },
                set: { value in
                    zoomPercent = value
                    viewport = .camera(
                        center: CLLocationCoordinate2D(latitude: 30, longitude: 105),
                        zoom: 0.85 + value / 125,
                        bearing: 0,
                        pitch: 0
                    )
                }
            ), in: 50...200, step: 5)
            .tint(AppTheme.accent)
            .accessibilityLabel(copy.home.zoom)
            .accessibilityValue("\(Int(zoomPercent))%")

            Text("\(Int(zoomPercent))%")
                .font(.caption.monospacedDigit().weight(.semibold))
                .foregroundStyle(AppTheme.primaryText)
                .frame(width: 46, alignment: .trailing)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(.ultraThinMaterial)
        .clipShape(Capsule())
    }

    private var journeyLegend: some View {
        HStack(spacing: 10) {
            legendItem(
                color: Color(red: 0.95, green: 0.67, blue: 0.31),
                text: AppCopyProvider.currentLanguageCode == "zh" ? "家乡" : "Home"
            )
            legendItem(
                color: Color(red: 0.19, green: 0.75, blue: 0.62),
                text: AppCopyProvider.currentLanguageCode == "zh" ? "去过" : "Visited"
            )
            HStack(spacing: 4) {
                Image(systemName: "flag.fill")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(AppTheme.accent)
                Text(AppCopyProvider.currentLanguageCode == "zh" ? "旅程" : "Journey")
            }
        }
        .font(.caption2.weight(.medium))
        .foregroundStyle(AppTheme.secondaryText)
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(.ultraThinMaterial)
        .clipShape(Capsule())
        .allowsHitTesting(false)
    }

    private func legendItem(color: Color, text: String) -> some View {
        HStack(spacing: 4) {
            Circle()
                .fill(color)
                .frame(width: 7, height: 7)
            Text(text)
        }
    }
}

private struct JourneyMapPin: Identifiable {
    let journey: Journey
    let coordinate: CLLocationCoordinate2D

    var id: Journey.ID { journey.id }
}
