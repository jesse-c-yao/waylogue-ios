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
                countryCode: admin == "Taiwan" ? "CHN" : rawCode,
                continent: continent,
                labelLongitude: labelLongitude,
                labelLatitude: labelLatitude,
                labelRank: labelRank.intValue,
                polygons: polygons
            )
        }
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
