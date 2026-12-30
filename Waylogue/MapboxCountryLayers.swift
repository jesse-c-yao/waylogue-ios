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
    static let selectionOrange = UIColor(red: 0.95, green: 0.67, blue: 0.31, alpha: 1)
    static let homeBlue = UIColor(red: 0.145, green: 0.388, blue: 0.922, alpha: 1)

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

/// Offline ISO 3166-1 alpha-2 -> alpha-3 mapping for country list pickers.
enum CountryCodes {
    static let alpha3ByAlpha2: [String: String] = [
        "AD": "AND",
        "AE": "ARE",
        "AF": "AFG",
        "AG": "ATG",
        "AI": "AIA",
        "AL": "ALB",
        "AM": "ARM",
        "AO": "AGO",
        "AQ": "ATA",
        "AR": "ARG",
        "AS": "ASM",
        "AT": "AUT",
        "AU": "AUS",
        "AW": "ABW",
        "AX": "ALA",
        "AZ": "AZE",
        "BA": "BIH",
        "BB": "BRB",
        "BD": "BGD",
        "BE": "BEL",
        "BF": "BFA",
        "BG": "BGR",
        "BH": "BHR",
        "BI": "BDI",
        "BJ": "BEN",
        "BL": "BLM",
        "BM": "BMU",
        "BN": "BRN",
        "BO": "BOL",
        "BQ": "BES",
        "BR": "BRA",
        "BS": "BHS",
        "BT": "BTN",
        "BV": "BVT",
        "BW": "BWA",
        "BY": "BLR",
        "BZ": "BLZ",
        "CA": "CAN",
        "CC": "CCK",
        "CD": "COD",
        "CF": "CAF",
        "CG": "COG",
        "CH": "CHE",
        "CI": "CIV",
        "CK": "COK",
        "CL": "CHL",
        "CM": "CMR",
        "CN": "CHN",
        "CO": "COL",
        "CR": "CRI",
        "CU": "CUB",
        "CV": "CPV",
        "CW": "CUW",
        "CX": "CXR",
        "CY": "CYP",
        "CZ": "CZE",
        "DE": "DEU",
        "DJ": "DJI",
        "DK": "DNK",
        "DM": "DMA",
        "DO": "DOM",
        "DZ": "DZA",
        "EC": "ECU",
        "EE": "EST",
        "EG": "EGY",
        "EH": "ESH",
        "ER": "ERI",
        "ES": "ESP",
        "ET": "ETH",
        "FI": "FIN",
        "FJ": "FJI",
        "FK": "FLK",
        "FM": "FSM",
        "FO": "FRO",
        "FR": "FRA",
        "GA": "GAB",
        "GB": "GBR",
        "GD": "GRD",
        "GE": "GEO",
        "GF": "GUF",
        "GG": "GGY",
        "GH": "GHA",
        "GI": "GIB",
        "GL": "GRL",
        "GM": "GMB",
        "GN": "GIN",
        "GP": "GLP",
        "GQ": "GNQ",
        "GR": "GRC",
        "GS": "SGS",
        "GT": "GTM",
        "GU": "GUM",
        "GW": "GNB",
        "GY": "GUY",
        "HK": "HKG",
        "HM": "HMD",
        "HN": "HND",
        "HR": "HRV",
        "HT": "HTI",
        "HU": "HUN",
        "ID": "IDN",
        "IE": "IRL",
        "IL": "ISR",
        "IM": "IMN",
        "IN": "IND",
        "IO": "IOT",
        "IQ": "IRQ",
        "IR": "IRN",
        "IS": "ISL",
        "IT": "ITA",
        "JE": "JEY",
        "JM": "JAM",
        "JO": "JOR",
        "JP": "JPN",
        "KE": "KEN",
        "KG": "KGZ",
        "KH": "KHM",
        "KI": "KIR",
        "KM": "COM",
        "KN": "KNA",
        "KP": "PRK",
        "KR": "KOR",
        "KW": "KWT",
        "KY": "CYM",
        "KZ": "KAZ",
        "LA": "LAO",
        "LB": "LBN",
        "LC": "LCA",
        "LI": "LIE",
        "LK": "LKA",
        "LR": "LBR",
        "LS": "LSO",
        "LT": "LTU",
        "LU": "LUX",
        "LV": "LVA",
        "LY": "LBY",
        "MA": "MAR",
        "MC": "MCO",
        "MD": "MDA",
        "ME": "MNE",
        "MF": "MAF",
        "MG": "MDG",
        "MH": "MHL",
        "MK": "MKD",
        "ML": "MLI",
        "MM": "MMR",
        "MN": "MNG",
        "MO": "MAC",
        "MP": "MNP",
        "MQ": "MTQ",
        "MR": "MRT",
        "MS": "MSR",
        "MT": "MLT",
        "MU": "MUS",
        "MV": "MDV",
        "MW": "MWI",
        "MX": "MEX",
        "MY": "MYS",
        "MZ": "MOZ",
        "NA": "NAM",
        "NC": "NCL",
        "NE": "NER",
        "NF": "NFK",
        "NG": "NGA",
        "NI": "NIC",
        "NL": "NLD",
        "NO": "NOR",
        "NP": "NPL",
        "NR": "NRU",
        "NU": "NIU",
        "NZ": "NZL",
        "OM": "OMN",
        "PA": "PAN",
        "PE": "PER",
        "PF": "PYF",
        "PG": "PNG",
        "PH": "PHL",
        "PK": "PAK",
        "PL": "POL",
        "PM": "SPM",
        "PN": "PCN",
        "PR": "PRI",
        "PS": "PSE",
        "PT": "PRT",
        "PW": "PLW",
        "PY": "PRY",
        "QA": "QAT",
        "RE": "REU",
        "RO": "ROU",
        "RS": "SRB",
        "RU": "RUS",
        "RW": "RWA",
        "SA": "SAU",
        "SB": "SLB",
        "SC": "SYC",
        "SD": "SDN",
        "SE": "SWE",
        "SG": "SGP",
        "SH": "SHN",
        "SI": "SVN",
        "SJ": "SJM",
        "SK": "SVK",
        "SL": "SLE",
        "SM": "SMR",
        "SN": "SEN",
        "SO": "SOM",
        "SR": "SUR",
        "SS": "SSD",
        "ST": "STP",
        "SV": "SLV",
        "SX": "SXM",
        "SY": "SYR",
        "SZ": "SWZ",
        "TC": "TCA",
        "TD": "TCD",
        "TF": "ATF",
        "TG": "TGO",
        "TH": "THA",
        "TJ": "TJK",
        "TK": "TKL",
        "TL": "TLS",
        "TM": "TKM",
        "TN": "TUN",
        "TO": "TON",
        "TR": "TUR",
        "TT": "TTO",
        "TV": "TUV",
        "TW": "TWN",
        "TZ": "TZA",
        "UA": "UKR",
        "UG": "UGA",
        "UM": "UMI",
        "US": "USA",
        "UY": "URY",
        "UZ": "UZB",
        "VA": "VAT",
        "VC": "VCT",
        "VE": "VEN",
        "VG": "VGB",
        "VI": "VIR",
        "VN": "VNM",
        "VU": "VUT",
        "WF": "WLF",
        "WS": "WSM",
        "YE": "YEM",
        "YT": "MYT",
        "ZA": "ZAF",
        "ZM": "ZMB",
        "ZW": "ZWE",
    ]

    static var all: [MapCountry] {
        alpha3ByAlpha2.map { alpha2, alpha3 in
            MapCountry(id: alpha3, alpha2: alpha2, name: alpha2, latitude: 0, longitude: 0).localized
        }
        .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    static func alpha2(forAlpha3 code: String) -> String? {
        guard !code.isEmpty else { return nil }
        return alpha3ByAlpha2.first { $0.value == code }?.key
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
    var selected: String? = nil
    var onSelect: (MapCountry) -> Void

    var body: some MapContent {
        FillLayer(id: WaylogueMapStyle.layerID, source: WaylogueMapStyle.sourceID)
            .sourceLayer("country_boundaries")
            .filter(WaylogueMapStyle.countryFilter)
            .fillColor(Exp(.switchCase,
                Exp(.eq, Exp(.get, "iso_3166_1_alpha_3"), selected ?? ""),
                WaylogueMapStyle.selectionOrange,
                Exp(.eq, Exp(.get, "iso_3166_1_alpha_3"), visits.home),
                WaylogueMapStyle.homeBlue,
                WaylogueMapStyle.visitedGreen
            ))
            .fillOpacity(Exp(.switchCase,
                Exp(.eq, Exp(.get, "iso_3166_1_alpha_3"), selected ?? ""), 0.28,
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
