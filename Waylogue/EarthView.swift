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

            VStack(spacing: 8) {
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

                globeLegend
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
        .background(AppTheme.background)
        .navigationDestination(item: $selectedCountry) { country in
            CountryMapView(country: country)
        }
    }

    private var globeLegend: some View {
        HStack(spacing: 12) {
            legendItem(
                color: Color(red: 0.96, green: 0.70, blue: 0.20),
                text: AppCopyProvider.currentLanguageCode == "zh"
                    ? "家乡"
                    : "Home"
            )
            legendItem(
                color: Color(red: 0.31, green: 0.76, blue: 0.67),
                text: AppCopyProvider.currentLanguageCode == "zh"
                    ? "去过"
                    : "Visited"
            )
            legendItem(
                color: Color(red: 0.38, green: 0.43, blue: 0.47),
                text: AppCopyProvider.currentLanguageCode == "zh"
                    ? "未去过"
                    : "Other"
            )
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
