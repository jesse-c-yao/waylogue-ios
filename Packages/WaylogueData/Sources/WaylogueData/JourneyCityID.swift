import Foundation

/// A map selection key, independent of individual journey UUIDs and translated titles.
public struct JourneyCityID: Hashable, Sendable {
    private enum City: Hashable, Sendable {
        case atlas(String)
        case name(String)
    }

    public let country: String
    private let city: City

    public init(country: String, cityID: String?, name: String) {
        self.country = country.uppercased()
        if let cityID, !cityID.isEmpty {
            city = .atlas(cityID)
        } else {
            let folded = name.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive],
                                      locale: Locale(identifier: "en_US_POSIX"))
            city = .name(folded.filter { $0.isLetter || $0.isNumber })
        }
    }
}
