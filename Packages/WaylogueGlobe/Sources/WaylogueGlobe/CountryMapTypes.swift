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

public struct GlobeUrbanArea: Identifiable, Hashable, Sendable {
    public let id: String
    public let cityID: String?
    public let center: GlobeCoordinate
    public let polygons: [GlobePolygon]

    public init(
        id: String,
        cityID: String?,
        center: GlobeCoordinate,
        polygons: [GlobePolygon]
    ) {
        self.id = id
        self.cityID = cityID
        self.center = center
        self.polygons = polygons
    }
}

public struct CountryMapData: Sendable {
    public let country: GlobeCountry
    public let countryPolygons: [GlobePolygon]
    public let regions: [GlobeRegion]
    public let cities: [GlobeCity]
    public let urbanAreas: [GlobeUrbanArea]

    public init(
        country: GlobeCountry,
        countryPolygons: [GlobePolygon],
        regions: [GlobeRegion],
        cities: [GlobeCity],
        urbanAreas: [GlobeUrbanArea]
    ) {
        self.country = country
        self.countryPolygons = countryPolygons
        self.regions = regions
        self.cities = cities
        self.urbanAreas = urbanAreas
    }

    public func region(
        containing coordinate: GlobeCoordinate
    ) -> GlobeRegion? {
        regions.first { region in
            region.polygons.contains { polygon in
                Self.contains(coordinate, polygon: polygon)
            }
        }
    }

    public func nearestCity(
        to coordinate: GlobeCoordinate,
        maximumDistance: Double
    ) -> GlobeCity? {
        cities
            .map { city in
                (city, Self.squaredDistance(coordinate, city.coordinate))
            }
            .filter { $0.1 <= maximumDistance * maximumDistance }
            .min { $0.1 < $1.1 }?
            .0
    }

    private static func contains(
        _ coordinate: GlobeCoordinate,
        polygon: GlobePolygon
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
        _ first: GlobeCoordinate,
        _ second: GlobeCoordinate
    ) -> Double {
        let latitudeDelta = first.latitude - second.latitude
        let longitudeDelta = first.longitude - second.longitude
        return latitudeDelta * latitudeDelta
            + longitudeDelta * longitudeDelta
    }
}
