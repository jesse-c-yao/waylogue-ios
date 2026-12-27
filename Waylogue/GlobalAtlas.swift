import CoreLocation
import Foundation
import WaylogueData

struct AtlasCity: Codable, Identifiable, Hashable {
    let id: String
    let country: String
    let name: String
    let names: [String: String]
    let rank: Int
    let lon: Double
    let lat: Double

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: lat, longitude: lon)
    }

    var displayName: String {
        if AppCopyProvider.currentLanguageCode == "zh" {
            return names["zh-Hans"] ?? names["zh"] ?? name
        }
        return names["en"] ?? name
    }
}

enum GlobalAtlas {
    static let cities: [AtlasCity] = {
        guard let url = Bundle.main.url(forResource: "global-cities", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return [] }
        return (try? JSONDecoder().decode([AtlasCity].self, from: data)) ?? []
    }()
    private static let byCountry = Dictionary(grouping: cities, by: \.country)
    private static let byID = Dictionary(cities.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })

    static func cities(in country: String) -> [AtlasCity] { byCountry[country.uppercased()] ?? [] }

    static func identity(for journey: Journey) -> JourneyCityID? {
        guard let country = journey.countryCode else { return nil }
        return JourneyCityID(country: country, cityID: GlobalAtlas.city(for: journey)?.id ?? journey.cityCode,
                             name: journey.destination)
    }

    static func city(id: String, in country: String) -> AtlasCity? {
        guard let city = byID[id], city.country == country else { return nil }
        return city
    }

    static func city(for journey: Journey) -> AtlasCity? {
        if let id = journey.cityCode, let city = byID[id],
           city.country == journey.countryCodeAlpha2 { return city }
        guard let country = journey.countryCodeAlpha2 else { return nil }
        return city(named: journey.destination, in: country)
    }

    static func city(named name: String, in country: String) -> AtlasCity? {
        let query = normalized(name)
        guard !query.isEmpty else { return nil }
        let matches = cities(in: country).filter { city in
            ([city.name] + Array(city.names.values)).contains { normalized($0) == query }
        }
        return matches.count == 1 ? matches[0] : nil
    }

    static func normalized(_ name: String) -> String {
        let value = name.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive],
                                 locale: Locale(identifier: "en_US"))
        let trimmed = value.hasSuffix("市") ? String(value.dropLast()) : value
        return trimmed.lowercased().filter { $0.isLetter || $0.isNumber }
    }

    static func geometryURL(for country: String) -> URL? {
        Bundle.main.url(forResource: country.uppercased(), withExtension: "geojson", subdirectory: "AtlasCountries")
    }
}
