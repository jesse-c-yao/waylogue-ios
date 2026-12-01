import SwiftUI
import WaylogueData
import WaylogueGlobe

struct EarthView: View {
    private let copy = AppCopyProvider.current.waylogue

    @EnvironmentObject private var model: AppModel
    @State private var zoomPercent = 100.0
    @State private var selectedCountry: GlobeCountry?

    private var highlightedCountryCodes: Set<String> {
        Set(model.journeys.compactMap(\.countryCode))
    }

    private var markers: [GlobeMarker] {
        model.journeys.compactMap { journey in
            guard let latitude = journey.latitude,
                  let longitude = journey.longitude else {
                return nil
            }

            return GlobeMarker(
                id: journey.id.uuidString,
                latitude: latitude,
                longitude: longitude,
                label: journey.destination
            )
        }
    }

    var body: some View {
        ZStack(alignment: .top) {
            WaylogueGlobeView(
                zoomPercent: $zoomPercent,
                languageCode: AppCopyProvider.currentLanguageCode,
                homeCountryCode: "CHN",
                initialLongitude: CountryAtlas.country(code: "CHN")?.centerLongitude ?? 0,
                highlightedCountryCodes: highlightedCountryCodes,
                markers: markers,
                onCountrySelect: { country in
                    selectedCountry = country
                }
            )
            .ignoresSafeArea(edges: .bottom)

            HStack(spacing: 12) {
                Text(copy.home.zoom)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppTheme.secondaryText)

                Slider(
                    value: $zoomPercent,
                    in: 50...200,
                    step: 5
                )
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
        .background(AppTheme.background)
        .navigationDestination(item: $selectedCountry) { country in
            CountryMapView(country: country)
        }
    }
}
