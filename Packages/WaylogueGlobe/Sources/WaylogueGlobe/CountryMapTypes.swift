import Foundation

public struct GlobeCoordinate: Hashable, Sendable {
    public let latitude: Double
    public let longitude: Double

    public init(latitude: Double, longitude: Double) {
        self.latitude = latitude
        self.longitude = longitude
    }
}

public struct GlobePolygon: Hashable, Sendable {
    public let rings: [[GlobeCoordinate]]

    public init(rings: [[GlobeCoordinate]]) {
        self.rings = rings
    }
}

public struct GlobeRegion: Identifiable, Hashable, Sendable {
    public let id: String
    public let nameEN: String
    public let nameZH: String
    public let center: GlobeCoordinate
    public let polygons: [GlobePolygon]

    public init(
        id: String,
        nameEN: String,
        nameZH: String,
        center: GlobeCoordinate,
        polygons: [GlobePolygon]
    ) {
        self.id = id
        self.nameEN = nameEN
        self.nameZH = nameZH
        self.center = center
        self.polygons = polygons
    }
}

public struct GlobeCity: Identifiable, Hashable, Sendable {
    public let id: String
    public let nameEN: String
    public let nameZH: String
    public let coordinate: GlobeCoordinate
    public let rank: Int

    public init(
        id: String,
        nameEN: String,
        nameZH: String,
        coordinate: GlobeCoordinate,
        rank: Int
    ) {
        self.id = id
        self.nameEN = nameEN
        self.nameZH = nameZH
        self.coordinate = coordinate
        self.rank = rank
    }
}

public struct CountryMapData: Sendable {
    public let country: GlobeCountry
    public let countryPolygons: [GlobePolygon]
    public let regions: [GlobeRegion]
    public let cities: [GlobeCity]

    public init(
        country: GlobeCountry,
        countryPolygons: [GlobePolygon],
        regions: [GlobeRegion],
        cities: [GlobeCity]
    ) {
        self.country = country
        self.countryPolygons = countryPolygons
        self.regions = regions
        self.cities = cities
    }
}
