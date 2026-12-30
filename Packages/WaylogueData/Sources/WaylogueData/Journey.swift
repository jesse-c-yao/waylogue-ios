import Foundation

/// Locale override used for display names. The app sets this at startup so
/// generated titles and place names follow the selected UI language.
public enum AppLocale {
    public static var languageCode: String = Locale.current.language.languageCode?.identifier ?? "en"
}

public struct JourneyStop: Codable, Hashable, Identifiable, Sendable {
    public let id: UUID
    public var countryCode: String
    public var countryCodeAlpha2: String
    public var cityCode: String?
    public var destination: String

    public init(
        id: UUID = UUID(),
        countryCode: String,
        countryCodeAlpha2: String,
        cityCode: String? = nil,
        destination: String
    ) {
        self.id = id
        self.countryCode = countryCode
        self.countryCodeAlpha2 = countryCodeAlpha2
        self.cityCode = cityCode
        self.destination = destination
    }

    public var countryName: String? {
        Locale(identifier: AppLocale.languageCode).localizedString(forRegionCode: countryCodeAlpha2) ?? countryCode
    }

    public var cityLabel: String? {
        let city = destination.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !city.isEmpty else { return nil }
        if let countryName, city.localizedCaseInsensitiveCompare(countryName) == .orderedSame { return nil }
        if countryCodeAlpha2 == "SG" || countryCode == "SGP" { return nil }
        return city
    }

    public var placeName: String {
        let city = destination.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let countryName, !countryName.isEmpty else { return city }
        if countryCodeAlpha2 == "SG" || countryCode == "SGP" || city.isEmpty ||
            city.localizedCaseInsensitiveCompare(countryName) == .orderedSame { return countryName }
        return countryName + " – " + city
    }
}

public struct Journey: Codable, Hashable, Identifiable, Sendable {
    public let id: UUID
    // Version 1 always stored a title. Treat it as authored, even if it resembles a generated one.
    public var customTitle: String?
    public var title: String {
        get { customTitle ?? automaticTitle }
        set { customTitle = newValue }
    }

    private enum CodingKeys: String, CodingKey {
        case id, customTitle = "title", destination, startDate, endDate, companions, notes, article
        case coverImageData, photoIDs, videoIDs, photoAlbumIDs, videoAlbumIDs
        case countryCode, countryCodeAlpha2, cityCode, stops, createdAt
    }
    public var destination: String
    public var startDate: JourneyDay?
    public var endDate: JourneyDay?
    public var companions: [String]
    public var notes: String
    public var article: String?
    public var photoIDs: [String]?
    public var videoIDs: [String]?
    public var photoAlbumIDs: [String]?
    public var videoAlbumIDs: [String]?
    public var coverImageData: Data?
    public var countryCode: String?
    public var countryCodeAlpha2: String?
    public var cityCode: String?
    public var stops: [JourneyStop]?
    public var createdAt: Date

    public init(
        id: UUID = UUID(),
        title: String? = nil,
        destination: String,
        startDate: Date? = nil,
        endDate: Date? = nil,
        companions: [String] = [],
        notes: String = "",
        article: String? = nil,
        photoIDs: [String]? = nil,
        videoIDs: [String]? = nil,
        photoAlbumIDs: [String]? = nil,
        videoAlbumIDs: [String]? = nil,
        coverImageData: Data? = nil,
        countryCode: String? = nil,
        countryCodeAlpha2: String? = nil,
        cityCode: String? = nil,
        stops: [JourneyStop]? = nil,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.customTitle = title
        self.destination = destination
        self.startDate = startDate.map { JourneyDay($0) }
        self.endDate = endDate.map { JourneyDay($0) }
        self.companions = companions
        self.notes = notes
        self.article = article
        self.photoIDs = photoIDs
        self.videoIDs = videoIDs
        self.photoAlbumIDs = photoAlbumIDs
        self.videoAlbumIDs = videoAlbumIDs
        self.coverImageData = coverImageData
        self.countryCode = countryCode
        self.countryCodeAlpha2 = countryCodeAlpha2
        self.cityCode = cityCode
        self.stops = stops
        self.createdAt = createdAt
    }

    public var countryName: String? {
        countryCodeAlpha2.flatMap {
            Locale(identifier: AppLocale.languageCode).localizedString(forRegionCode: $0)
        } ?? countryCode
    }

    public var resolvedStops: [JourneyStop] {
        if let stops, !stops.isEmpty { return stops }
        guard let countryCode, !countryCode.isEmpty else { return [] }
        return [JourneyStop(countryCode: countryCode, countryCodeAlpha2: countryCodeAlpha2 ?? "",
                            cityCode: cityCode, destination: destination)]
    }

    public var placeName: String {
        let stops = resolvedStops
        guard !stops.isEmpty else {
            return destination.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return stops.map(\.placeName).joined(separator: " · ")
    }

    public var dateText: String? {
        switch (startDate, endDate) {
        case let (start?, end?) where start != end: return "\(start) – \(end)"
        case let (start?, _): return start.description
        case let (_, end?): return end.description
        default: return nil
        }
    }

    public var automaticTitle: String {
        let stops = resolvedStops
        var body: String
        if stops.isEmpty {
            body = destination.trimmingCharacters(in: .whitespacesAndNewlines)
        } else {
            let countryKeys = Set(stops.map { $0.countryCodeAlpha2.isEmpty ? $0.countryCode : $0.countryCodeAlpha2 })
            if countryKeys.count <= 1 {
                body = stops.first?.countryName ?? stops.first?.countryCode ?? ""
            } else {
                var parts = stops.map { $0.countryName ?? $0.countryCode }
                if let city = stops.last?.cityLabel {
                    parts.append(city)
                }
                body = parts.joined(separator: " -> ")
            }
        }
        guard let start = startDate?.description, !start.isEmpty else { return body }
        return start + ", " + body
    }

    /// Prefer a known visit day over an undated entry. Creation time breaks ties.
    public static func latestVisit(in visits: [Journey]) -> Journey? {
        visits.max { lhs, rhs in
            let left = lhs.endDate ?? lhs.startDate
            let right = rhs.endDate ?? rhs.startDate
            switch (left, right) {
            case let (a?, b?) where a != b: return a < b
            case (nil, _?): return true
            case (_?, nil): return false
            default: return lhs.createdAt < rhs.createdAt
            }
        }
    }

    /// Both calendar days are part of the trip, even across daylight-saving changes.
    public var durationDays: Int? {
        guard let start = startDate?.date(in: .gmt), let end = endDate?.date(in: .gmt), start <= end else {
            return nil
        }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar.dateComponents([.day], from: start, to: end).day.map { $0 + 1 }
    }

    public var hasValidDates: Bool {
        guard let startDate, let endDate else { return true }
        return startDate <= endDate
    }

    public var hasLocation: Bool {
        let stops = resolvedStops
        return !stops.isEmpty && stops.allSatisfy {
            !$0.countryCode.isEmpty && !$0.destination.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }
}

public struct AtlasArchive: Codable, Sendable {
    public static let currentFormatVersion = 2

    public let formatVersion: Int
    public let exportedAt: Date
    public let journeys: [Journey]

    public init(exportedAt: Date = Date(), journeys: [Journey]) {
        self.formatVersion = Self.currentFormatVersion
        self.exportedAt = exportedAt
        self.journeys = journeys
    }
}
