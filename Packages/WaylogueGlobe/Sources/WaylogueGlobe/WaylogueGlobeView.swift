import SwiftUI

public struct WaylogueGlobeView: View {
    @Binding private var zoomPercent: Double

    private let languageCode: String
    private let homeCountryCode: String
    private let initialLongitude: Double
    private let highlightedCountryCodes: Set<String>
    private let markers: [GlobeMarker]
    private let onCountrySelect: (GlobeCountry) -> Void

    public init(
        zoomPercent: Binding<Double>,
        languageCode: String,
        homeCountryCode: String,
        initialLongitude: Double = 0,
        highlightedCountryCodes: Set<String>,
        markers: [GlobeMarker],
        onCountrySelect: @escaping (GlobeCountry) -> Void = { _ in }
    ) {
        _zoomPercent = zoomPercent
        self.languageCode = languageCode
        self.homeCountryCode = homeCountryCode
        self.initialLongitude = initialLongitude
        self.highlightedCountryCodes = highlightedCountryCodes
        self.markers = markers
        self.onCountrySelect = onCountrySelect
    }

    public var body: some View {
        ZStack {
            GalaxyBackdrop()

            GlobeRealityView(
                markers: markers,
                languageCode: languageCode,
                homeCountryCode: homeCountryCode,
                initialLongitude: initialLongitude,
                highlightedCountryCodes: highlightedCountryCodes,
                zoomPercent: $zoomPercent,
                onCountrySelect: onCountrySelect
            )
        }
    }
}
