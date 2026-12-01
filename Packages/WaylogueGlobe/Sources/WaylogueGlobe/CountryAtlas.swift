import Foundation

struct PoliticalCountryFeature {
    let admin: String
    let nameEN: String
    let nameZH: String
    let countryCode: String
    let continent: String
    let labelLongitude: Double
    let labelLatitude: Double
    let labelRank: Int
    let polygons: [[[[Double]]]]

    var globeCountry: GlobeCountry {
        GlobeCountry(
            id: countryCode,
            nameEN: nameEN,
            nameZH: nameZH,
            continent: continent,
            centerLatitude: labelLatitude,
            centerLongitude: labelLongitude
        )
    }

    var isChina: Bool {
        countryCode == "CHN"
    }

    var isTaiwan: Bool {
        admin == "Taiwan"
    }

    func displayName(language: String) -> String? {
        guard !isTaiwan else {
            return nil
        }

        if isChina {
            return language == "zh" ? "中国" : "China"
        }

        return language == "zh" ? nameZH : nameEN
    }
}

public enum CountryAtlas {
    static let shared = load()
    private static let regionsByCountry = loadMapRegions()
    private static let citiesByCountry = loadMapCities()
    private static let urbanAreasByCountry = loadUrbanAreas()

    public static func country(
        latitude: Double,
        longitude: Double
    ) -> GlobeCountry? {
        guard let feature = feature(latitude: latitude, longitude: longitude) else {
            return nil
        }

        if feature.isTaiwan {
            return country(code: "CHN")
        }

        return feature.globeCountry
    }

    public static func country(code: String) -> GlobeCountry? {
        shared.first {
            $0.countryCode == code && !$0.isTaiwan
        }?.globeCountry
    }

    public static func countryCode(
        latitude: Double,
        longitude: Double
    ) -> String? {
        country(latitude: latitude, longitude: longitude)?.id
    }

    public static func mapData(for code: String) -> CountryMapData? {
        guard let country = country(code: code) else {
            return nil
        }

        let countryPolygons = shared
            .filter { $0.countryCode == code }
            .flatMap { $0.polygons }
            .map(globePolygon)

        return CountryMapData(
            country: country,
            countryPolygons: countryPolygons,
            regions: regionsByCountry[code] ?? [],
            cities: citiesByCountry[code] ?? [],
            urbanAreas: urbanAreasByCountry[code] ?? []
        )
    }

    private static func feature(
        latitude: Double,
        longitude: Double
    ) -> PoliticalCountryFeature? {
        let location = [longitude, latitude]
        return shared.first { feature in
            feature.polygons.contains { polygon in
                contains(location: location, polygon: polygon)
            }
        }
    }

    private static func load() -> [PoliticalCountryFeature] {
        guard let url = Bundle.module.url(
            forResource: "ne_110m_admin_0_countries",
            withExtension: "geojson"
        ),
        let data = try? Data(contentsOf: url),
        let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
        let features = root["features"] as? [[String: Any]] else {
            assertionFailure("Unable to load country boundaries")
            return []
        }

        return features.compactMap { feature in
            guard let properties = feature["properties"] as? [String: Any],
                  let geometry = feature["geometry"] as? [String: Any],
                  let admin = properties["ADMIN"] as? String,
                  let nameEN = properties["NAME_EN"] as? String,
                  let nameZH = properties["NAME_ZH"] as? String,
                  let rawCode = properties["ADM0_A3"] as? String,
                  let continent = properties["CONTINENT"] as? String,
                  let labelLongitude = properties["LABEL_X"] as? Double,
                  let labelLatitude = properties["LABEL_Y"] as? Double,
                  let labelRank = properties["LABELRANK"] as? NSNumber,
                  let polygons = polygons(from: geometry) else {
                return nil
            }

            return PoliticalCountryFeature(
                admin: admin,
                nameEN: nameEN,
                nameZH: nameZH,
                countryCode: normalizeCountryCode(
                    admin == "Taiwan" ? "TWN" : rawCode
                ),
                continent: continent,
                labelLongitude: labelLongitude,
                labelLatitude: labelLatitude,
                labelRank: labelRank.intValue,
                polygons: polygons
            )
        }
    }


private static func loadMapRegions() -> [String: [GlobeRegion]] {
    guard let url = Bundle.module.url(
        forResource: "ne_50m_admin_1_states_provinces",
        withExtension: "geojson"
    ),
    let data = try? Data(contentsOf: url),
    let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
    let features = root["features"] as? [[String: Any]] else {
        assertionFailure("Unable to load administrative regions")
        return [:]
    }

    var result: [String: [GlobeRegion]] = [:]

    for (index, feature) in features.enumerated() {
        guard let properties = feature["properties"] as? [String: Any],
              let geometry = feature["geometry"] as? [String: Any],
              let rawCode = properties["adm0_a3"] as? String,
              let nameEN = properties["name_en"] as? String,
              let latitude = properties["latitude"] as? Double,
              let longitude = properties["longitude"] as? Double,
              let polygons = polygons(from: geometry) else {
            continue
        }

        let code = normalizeCountryCode(rawCode)
        let nameZH = properties["name_zh"] as? String ?? nameEN
        let regionID = properties["adm1_code"] as? String
            ?? "\(code)-\(nameEN)-\(index)"
        let region = GlobeRegion(
            id: regionID,
            nameEN: nameEN,
            nameZH: nameZH,
            center: GlobeCoordinate(
                latitude: latitude,
                longitude: longitude
            ),
            polygons: polygons.map(globePolygon)
        )
        result[code, default: []].append(region)
    }

    return result
}

private static func loadMapCities() -> [String: [GlobeCity]] {
    guard let url = Bundle.module.url(
        forResource: "ne_50m_populated_places",
        withExtension: "geojson"
    ),
    let data = try? Data(contentsOf: url),
    let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
    let features = root["features"] as? [[String: Any]] else {
        assertionFailure("Unable to load populated places")
        return [:]
    }

    var result: [String: [GlobeCity]] = [:]

    for (index, feature) in features.enumerated() {
        guard let properties = feature["properties"] as? [String: Any],
              let rawCode = properties["ADM0_A3"] as? String,
              let nameEN = properties["NAME_EN"] as? String,
              let latitude = properties["LATITUDE"] as? Double,
              let longitude = properties["LONGITUDE"] as? Double else {
            continue
        }

        let code = normalizeCountryCode(rawCode)
        let nameZH = properties["NAME_ZH"] as? String ?? nameEN
        let rank = (properties["SCALERANK"] as? NSNumber)?.intValue ?? 10
        let neID = (properties["NE_ID"] as? NSNumber)?.int64Value
        let city = GlobeCity(
            id: neID.map(String.init) ?? "\(code)-\(index)",
            nameEN: nameEN,
            nameZH: nameZH,
            coordinate: GlobeCoordinate(
                latitude: latitude,
                longitude: longitude
            ),
            rank: rank
        )
        result[code, default: []].append(city)
    }

    return result
}

private static func globePolygon(
    _ polygon: [[[Double]]]
) -> GlobePolygon {
    GlobePolygon(
        rings: polygon.map { ring in
            ring.compactMap { coordinate in
                guard coordinate.count >= 2 else {
                    return nil
                }

                return GlobeCoordinate(
                    latitude: coordinate[1],
                    longitude: coordinate[0]
                )
            }
        }
    )
}

private static func normalizeCountryCode(_ code: String) -> String {
    code == "TWN" ? "CHN" : code
}


    private static func loadUrbanAreas() -> [String: [GlobeUrbanArea]] {
        guard let url = Bundle.module.url(
            forResource: "ne_50m_urban_areas",
            withExtension: "geojson"
        ),
        let data = try? Data(contentsOf: url),
        let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
        let features = root["features"] as? [[String: Any]] else {
            assertionFailure("Unable to load urban areas")
            return [:]
        }

        var result: [String: [GlobeUrbanArea]] = [:]

        for (index, feature) in features.enumerated() {
            guard let geometry = feature["geometry"] as? [String: Any],
                  let polygons = polygons(from: geometry) else {
                continue
            }

            let coordinates = polygons
                .flatMap { $0 }
                .flatMap { $0 }
            guard let minimumLatitude = coordinates.map({ $0[1] }).min(),
                  let maximumLatitude = coordinates.map({ $0[1] }).max(),
                  let minimumLongitude = coordinates.map({ $0[0] }).min(),
                  let maximumLongitude = coordinates.map({ $0[0] }).max() else {
                continue
            }

            let center = GlobeCoordinate(
                latitude: (minimumLatitude + maximumLatitude) / 2,
                longitude: (minimumLongitude + maximumLongitude) / 2
            )
            guard let country = country(
                latitude: center.latitude,
                longitude: center.longitude
            ) else {
                continue
            }

            let city: GlobeCity?
            if let cities = citiesByCountry[country.id] {
                city = cities.min { first, second in
                    let firstLatitudeDelta = first.coordinate.latitude
                        - center.latitude
                    let firstLongitudeDelta = first.coordinate.longitude
                        - center.longitude
                    let secondLatitudeDelta = second.coordinate.latitude
                        - center.latitude
                    let secondLongitudeDelta = second.coordinate.longitude
                        - center.longitude

                    return firstLatitudeDelta * firstLatitudeDelta
                        + firstLongitudeDelta * firstLongitudeDelta
                        < secondLatitudeDelta * secondLatitudeDelta
                        + secondLongitudeDelta * secondLongitudeDelta
                }
            } else {
                city = nil
            }

            let urbanArea = GlobeUrbanArea(
                id: "urban-\(country.id)-\(index)",
                cityID: city?.id,
                center: center,
                polygons: polygons.map(globePolygon)
            )
            result[country.id, default: []].append(urbanArea)
        }

        return result
    }

    private static func polygons(
        from geometry: [String: Any]
    ) -> [[[[Double]]]]? {
        guard let type = geometry["type"] as? String,
              let coordinates = geometry["coordinates"] else {
            return nil
        }

        switch type {
        case "Polygon":
            guard let polygon = coordinates as? [[[Double]]] else {
                return nil
            }
            return [polygon]
        case "MultiPolygon":
            return coordinates as? [[[[Double]]]]
        default:
            return nil
        }
    }

    private static func contains(
        location: [Double],
        polygon: [[[Double]]]
    ) -> Bool {
        var inside = false

        for ring in polygon {
            guard ring.count > 2 else {
                continue
            }

            var previous = ring[ring.count - 1]

            for point in ring {
                let intersects = (point[1] > location[1]) != (previous[1] > location[1])
                    && location[0] < (
                        (previous[0] - point[0])
                        * (location[1] - point[1])
                        / (previous[1] - point[1])
                        + point[0]
                    )

                if intersects {
                    inside.toggle()
                }

                previous = point
            }
        }

        return inside
    }
}
