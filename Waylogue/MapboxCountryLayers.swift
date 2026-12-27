import MapboxMaps
import SwiftUI
import WaylogueData

/// Country geometry comes from Mapbox Countries v1.
struct MapCountry: Identifiable, Hashable, Codable {
    var localized: MapCountry {
        let locale = Locale(identifier: AppCopyProvider.currentLanguageCode)
        return MapCountry(id: id, alpha2: alpha2,
                          name: locale.localizedString(forRegionCode: alpha2) ?? name,
                          latitude: latitude, longitude: longitude)
    }

    let id: String
    let alpha2: String
    let name: String
    let latitude: Double
    let longitude: Double

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
}

struct CountryVisits {
    let home: String
    let visited: Set<String>

    init(home: String, codes: [String] = []) {
        self.home = home
        visited = Set(codes).subtracting([home])
    }
}

enum WaylogueMapStyle {
    static let sourceID = "waylogue-countries"
    static let layerID = "waylogue-country-fill"
    static let visitedGreen = UIColor(red: 0.01, green: 0.52, blue: 0.36, alpha: 1)

    // Use one worldview for the basemap and the country overlay.
    static var countryFilter: Exp {
        Exp(.all,
            Exp(.eq, Exp(.get, "disputed"), "false"),
            Exp(.any,
                Exp(.eq, Exp(.get, "worldview"), "all"),
                Exp(.inExpression, "CN", Exp(.get, "worldview"))
            )
        )
    }

    static func countryFilter(code: String) -> Exp {
        Exp(.all, countryFilter, Exp(.eq, Exp(.get, "iso_3166_1_alpha_3"), code))
    }

    static func visitedFilter(codes: Set<String>) -> Exp {
        Exp(.inExpression, Exp(.get, "iso_3166_1_alpha_3"),
            Exp(.literal, codes.sorted()))
    }

    static func name(code: String, english: String?) -> String {
        if AppCopyProvider.currentLanguageCode == "zh",
           let name = Locale(identifier: "zh_CN").localizedString(forRegionCode: code) {
            return name
        }
        return english ?? code
    }

    static var hasToken: Bool {
        guard let token = Bundle.main.object(forInfoDictionaryKey: "MBXAccessToken") as? String else {
            return false
        }
        return !token.isEmpty && !token.hasPrefix("$(") && token != "pk.your_public_token_here"
    }
}

/// Resolve a user-entered city for display. Coordinates remain in memory only.
enum CityLocator {
    private struct Response: Decodable {
        let features: [Feature]
    }

    private struct Feature: Decodable {
        let geometry: Geometry
        let properties: Properties
    }

    private struct Geometry: Decodable {
        let coordinates: [Double]
    }

    private struct Properties: Decodable {
        let context: Context
    }

    private struct Context: Decodable {
        let country: Country?
    }

    private struct Country: Decodable {
        let country_code_alpha_3: String?
    }

    static func coordinate(
        city: String, countryCode: String, countryCodeAlpha2: String?
    ) async -> CLLocationCoordinate2D? {
        guard let token = Bundle.main.object(forInfoDictionaryKey: "MBXAccessToken") as? String,
              var url = URLComponents(string: "https://api.mapbox.com/search/geocode/v6/forward") else {
            return nil
        }
        url.queryItems = [
            URLQueryItem(name: "q", value: countryCodeAlpha2 == nil ? "\(city), \(countryCode)" : city),
            URLQueryItem(name: "types", value: "place,region"),
            URLQueryItem(name: "limit", value: "5"),
            URLQueryItem(name: "worldview", value: "cn"),
            URLQueryItem(name: "access_token", value: token)
        ]
        if let countryCodeAlpha2 {
            url.queryItems?.append(URLQueryItem(name: "country", value: countryCodeAlpha2.lowercased()))
        }
        guard let requestURL = url.url,
              let (data, response) = try? await URLSession.shared.data(from: requestURL),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let result = try? JSONDecoder().decode(Response.self, from: data),
              let feature = result.features.first(where: {
                  $0.properties.context.country?.country_code_alpha_3 == countryCode
              }),
              feature.geometry.coordinates.count >= 2 else { return nil }
        let coordinates = feature.geometry.coordinates
        return CLLocationCoordinate2D(latitude: coordinates[1], longitude: coordinates[0])
    }

    static func coordinates(for journeys: [Journey]) async -> [Journey.ID: CLLocationCoordinate2D] {
        var result: [Journey.ID: CLLocationCoordinate2D] = [:]
        for journey in journeys {
            guard !Task.isCancelled else { break }
            if let city = GlobalAtlas.city(for: journey) {
                result[journey.id] = city.coordinate
                continue
            }
            guard let countryCode = journey.countryCode,
                  let coordinate = await coordinate(
                    city: journey.destination, countryCode: countryCode,
                    countryCodeAlpha2: journey.countryCodeAlpha2
                  )
            else { continue }
            result[journey.id] = coordinate
        }
        return result
    }
}

struct CountrySource: MapContent {
    var body: some MapContent {
        VectorSource(id: WaylogueMapStyle.sourceID)
            .url("mapbox://mapbox.country-boundaries-v1")
    }
}

/// Labels and administrative lines are filtered independently of Standard.
struct EarthCountryLabels: MapContent {

    private var labelName: Exp {
        let localized = AppCopyProvider.currentLanguageCode == "zh" ? "name_zh-Hans" : "name_en"
        return Exp(.coalesce, Exp(.get, localized), Exp(.get, "name"))
    }

    var body: some MapContent {
        VectorSource(id: "waylogue-place-labels")
            .url("mapbox://mapbox.mapbox-streets-v8")

        SymbolLayer(id: "waylogue-country-labels", source: "waylogue-place-labels")
            .sourceLayer("place_label")
            .filter(Exp(.all,
                Exp(.eq, Exp(.get, "class"), "country"),
                Exp(.any,
                    Exp(.eq, Exp(.get, "worldview"), "all"),
                    Exp(.inExpression, "CN", Exp(.get, "worldview"))
                )
            ))
            .textField(labelName)
            .textFont(["DIN Pro Medium", "Arial Unicode MS Regular"])
            .textSize(12)
            .textColor(UIColor(red: 0.16, green: 0.23, blue: 0.28, alpha: 1))
            .textHaloColor(UIColor.white)
            .textHaloWidth(1)
            .textAllowOverlap(false)
            .slot(.top)

        LineLayer(id: "waylogue-national-boundaries", source: "waylogue-place-labels")
            .sourceLayer("admin")
            .filter(Exp(.all, boundaryWorldview,
                Exp(.eq, Exp(.get, "admin_level"), 0),
                Exp(.eq, Exp(.get, "maritime"), "false")
            ))
            .lineColor(UIColor(red: 0.28, green: 0.37, blue: 0.43, alpha: 1))
            .lineWidth(1.1)
            .slot(.middle)


    }

    private var boundaryWorldview: Exp {
        Exp(.any, Exp(.eq, Exp(.get, "worldview"), "all"),
            Exp(.inExpression, "CN", Exp(.get, "worldview")))
    }


}

struct CountrySelectionLayer: MapContent {
    let visits: CountryVisits
    var onSelect: (MapCountry) -> Void

    var body: some MapContent {
        FillLayer(id: WaylogueMapStyle.layerID, source: WaylogueMapStyle.sourceID)
            .sourceLayer("country_boundaries")
            .filter(WaylogueMapStyle.countryFilter)
            .fillColor(Exp(.switchCase,
                Exp(.eq, Exp(.get, "iso_3166_1_alpha_3"), visits.home),
                UIColor(red: 0.95, green: 0.67, blue: 0.31, alpha: 1),
                WaylogueMapStyle.visitedGreen
            ))
            .fillOpacity(Exp(.switchCase,
                Exp(.eq, Exp(.get, "iso_3166_1_alpha_3"), visits.home), 0.28,
                WaylogueMapStyle.visitedFilter(codes: visits.visited), 0.48,
                0.0
            ))
            .slot(.middle)

        TapInteraction(.layer(WaylogueMapStyle.layerID)) { feature, context in
            guard let code = (feature.properties["iso_3166_1_alpha_3"] ?? nil)?.string,
                  let alpha2 = (feature.properties["iso_3166_1"] ?? nil)?.string,
                  context.isOnSurface else { return false }
            onSelect(MapCountry(
                id: code,
                alpha2: alpha2,
                name: WaylogueMapStyle.name(code: alpha2, english: (feature.properties["name_en"] ?? nil)?.string),
                latitude: context.coordinate.latitude,
                longitude: context.coordinate.longitude
            ))
            return true
        }
    }
}
