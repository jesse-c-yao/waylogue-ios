import Foundation

public struct GeoCoordinate: Hashable, Sendable {
    public let latitude: Double
    public let longitude: Double

    public init(latitude: Double, longitude: Double) {
        self.latitude = latitude
        self.longitude = longitude
    }
}

public struct GeoPolygon: Hashable, Sendable {
    public let rings: [[GeoCoordinate]]

    public init(rings: [[GeoCoordinate]]) {
        self.rings = rings
    }
}

public struct GeoRegion: Identifiable, Hashable, Sendable {
    public let id: String
    public let nameEN: String
    public let nameZH: String
    public let center: GeoCoordinate
    public let polygons: [GeoPolygon]

    public init(
        id: String,
        nameEN: String,
        nameZH: String,
        center: GeoCoordinate,
        polygons: [GeoPolygon]
    ) {
        self.id = id
        self.nameEN = nameEN
        self.nameZH = nameZH
        self.center = center
        self.polygons = polygons
    }
}

public struct GeoCity: Identifiable, Hashable, Sendable {
    public let id: String
    public let nameEN: String
    public let nameZH: String
    public let coordinate: GeoCoordinate
    public let rank: Int

    public init(
        id: String,
        nameEN: String,
        nameZH: String,
        coordinate: GeoCoordinate,
        rank: Int
    ) {
        self.id = id
        self.nameEN = nameEN
        self.nameZH = nameZH
        self.coordinate = coordinate
        self.rank = rank
    }
}

public struct GeoUrbanArea: Identifiable, Hashable, Sendable {
    public let id: String
    public let cityID: String?
    public let center: GeoCoordinate
    public let polygons: [GeoPolygon]

    public init(
        id: String,
        cityID: String?,
        center: GeoCoordinate,
        polygons: [GeoPolygon]
    ) {
        self.id = id
        self.cityID = cityID
        self.center = center
        self.polygons = polygons
    }
}

public struct CountryMapData: Sendable {
    public let country: AtlasCountry
    public let countryPolygons: [GeoPolygon]
    public let regions: [GeoRegion]
    public let cities: [GeoCity]
    public let urbanAreas: [GeoUrbanArea]

    public init(
        country: AtlasCountry,
        countryPolygons: [GeoPolygon],
        regions: [GeoRegion],
        cities: [GeoCity],
        urbanAreas: [GeoUrbanArea]
    ) {
        self.country = country
        self.countryPolygons = countryPolygons
        self.regions = regions
        self.cities = cities
        self.urbanAreas = urbanAreas
    }

    public func region(
        containing coordinate: GeoCoordinate
    ) -> GeoRegion? {
        regions.first { region in
            region.polygons.contains { polygon in
                Self.contains(coordinate, polygon: polygon)
            }
        }
    }

    public func nearestCity(
        to coordinate: GeoCoordinate,
        maximumDistance: Double
    ) -> GeoCity? {
        cities
            .map { city in
                (city, Self.squaredDistance(coordinate, city.coordinate))
            }
            .filter { $0.1 <= maximumDistance * maximumDistance }
            .min { $0.1 < $1.1 }?
            .0
    }

    private static func contains(
        _ coordinate: GeoCoordinate,
        polygon: GeoPolygon
    ) -> Bool {
        var inside = false

        for ring in polygon.rings {
            guard ring.count > 2 else {
                continue
            }

            var previous = ring[ring.count - 1]
            for point in ring {
                let intersects = (point.latitude > coordinate.latitude)
                    != (previous.latitude > coordinate.latitude)
                    && coordinate.longitude < (
                        (previous.longitude - point.longitude)
                        * (coordinate.latitude - point.latitude)
                        / (previous.latitude - point.latitude)
                        + point.longitude
                    )

                if intersects {
                    inside.toggle()
                }
                previous = point
            }
        }

        return inside
    }

    private static func squaredDistance(
        _ first: GeoCoordinate,
        _ second: GeoCoordinate
    ) -> Double {
        let latitudeDelta = first.latitude - second.latitude
        let longitudeDelta = first.longitude - second.longitude
        return latitudeDelta * latitudeDelta
            + longitudeDelta * longitudeDelta
    }
}
