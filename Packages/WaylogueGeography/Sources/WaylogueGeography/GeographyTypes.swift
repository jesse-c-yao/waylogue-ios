import Foundation

public struct JourneyMarker: Identifiable, Hashable, Sendable {
    public let id: String
    public let latitude: Double
    public let longitude: Double
    public let label: String

    public init(
        id: String,
        latitude: Double,
        longitude: Double,
        label: String
    ) {
        self.id = id
        self.latitude = latitude
        self.longitude = longitude
        self.label = label
    }
}

public struct AtlasCountry: Identifiable, Hashable, Sendable {
    public let id: String
    public let nameEN: String
    public let nameZH: String
    public let continent: String
    public let centerLatitude: Double
    public let centerLongitude: Double

    public init(
        id: String,
        nameEN: String,
        nameZH: String,
        continent: String,
        centerLatitude: Double,
        centerLongitude: Double
    ) {
        self.id = id
        self.nameEN = nameEN
        self.nameZH = nameZH
        self.continent = continent
        self.centerLatitude = centerLatitude
        self.centerLongitude = centerLongitude
    }

    public func displayName(languageCode: String) -> String {
        languageCode == "zh" ? nameZH : nameEN
    }
}
