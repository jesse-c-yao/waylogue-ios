import MapboxMaps
import SwiftUI

/// A reusable country-selection map without the sheet chrome.
struct CountryPickerMap: View {
    var homeCountryID: String?
    var maxZoom: Double = 4
    let onSelect: (MapCountry) -> Void

    @State private var viewport: Viewport = .camera(
        center: CLLocationCoordinate2D(latitude: 30, longitude: 105), zoom: 1.65
    )

    var body: some View {
        Group {
            if WaylogueMapStyle.hasToken {
                Map(viewport: $viewport) {
                    CountrySource()
                    CountrySelectionLayer(visits: CountryVisits(home: homeCountryID ?? "")) { country in
                        onSelect(country)
                    }
                    EarthCountryLabels()
                }
                .cameraBounds(CameraBoundsOptions(maxZoom: maxZoom))
                .mapStyle(.standard(
                    showPointOfInterestLabels: false,
                    showTransitLabels: false,
                    showPlaceLabels: false,
                    showRoadLabels: false,
                    showPedestrianRoads: false
                ))
            } else {
                ContentUnavailableView("Mapbox access token required", systemImage: "globe")
            }
        }
    }
}

struct LocationPickerView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var model: AppModel
    private let isChinese = AppCopyProvider.currentLanguageCode == "zh"
    var maxZoom: Double = 4
    let onSelect: (MapCountry) -> Void

    var body: some View {
        NavigationStack {
            CountryPickerMap(homeCountryID: model.profile.homeCountry.id, maxZoom: maxZoom) { country in
                onSelect(country)
                dismiss()
            }
            .navigationTitle(isChinese ? "选择国家" : "Choose country")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(isChinese ? "取消" : "Cancel") { dismiss() }
                }
            }
            .safeAreaInset(edge: .bottom) {
                Text(isChinese ? "轻点选择国家，可双指缩放。" : "Tap a country to select it. Pinch to zoom.")
                    .font(.footnote)
                    .padding(10)
                    .frame(maxWidth: .infinity)
                    .background(.ultraThinMaterial)
            }
        }
    }
}
