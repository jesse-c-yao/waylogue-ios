import Foundation

public struct Journey: Codable, Hashable, Identifiable, Sendable {
    public let id: UUID
    public var title: String
    public var destination: String
    public var startDate: Date
    public var endDate: Date
    public var companions: [String]
    public var notes: String
    public var coverImageData: Data?
    public var latitude: Double?
    public var longitude: Double?
    public var countryCode: String?
    public var createdAt: Date

    public init(
        id: UUID = UUID(),
        title: String,
        destination: String,
        startDate: Date,
        endDate: Date,
        companions: [String] = [],
        notes: String = "",
        coverImageData: Data? = nil,
        latitude: Double? = nil,
        longitude: Double? = nil,
        countryCode: String? = nil,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.destination = destination
        self.startDate = startDate
        self.endDate = endDate
        self.companions = companions
        self.notes = notes
        self.coverImageData = coverImageData
        self.latitude = latitude
        self.longitude = longitude
        self.countryCode = countryCode
        self.createdAt = createdAt
    }

    public var hasCoordinate: Bool {
        latitude != nil && longitude != nil
    }
}

public struct AtlasArchive: Codable, Sendable {
    public static let currentFormatVersion = 1

    public let formatVersion: Int
    public let exportedAt: Date
    public let journeys: [Journey]

    public init(exportedAt: Date = Date(), journeys: [Journey]) {
        self.formatVersion = Self.currentFormatVersion
        self.exportedAt = exportedAt
        self.journeys = journeys
    }
}
