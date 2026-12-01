import SwiftUI

public struct WaylogueGlobeView: View {
    @Binding private var zoomPercent: Double

    private let languageCode: String
    private let homeCountryCode: String
    private let highlightedCountryCodes: Set<String>
    private let markers: [GlobeMarker]

    public init(
        zoomPercent: Binding<Double>,
        languageCode: String,
        homeCountryCode: String,
        highlightedCountryCodes: Set<String>,
        markers: [GlobeMarker]
    ) {
        _zoomPercent = zoomPercent
        self.languageCode = languageCode
        self.homeCountryCode = homeCountryCode
        self.highlightedCountryCodes = highlightedCountryCodes
        self.markers = markers
    }

    public var body: some View {
        ZStack {
            GalaxyBackdrop()

            GlobeRealityView(
                markers: markers,
                languageCode: languageCode,
                homeCountryCode: homeCountryCode,
                highlightedCountryCodes: highlightedCountryCodes,
                zoomPercent: $zoomPercent
            )
        }
    }
}
