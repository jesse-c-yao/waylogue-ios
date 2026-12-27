import Foundation

public enum OfflineJourneyStoreError: Error, LocalizedError {
    case unsupportedArchiveVersion(Int)
    case journeyNotFound(UUID)
    case duplicateJourney(UUID)

    public var errorDescription: String? {
        switch self {
        case let .unsupportedArchiveVersion(version):
            return "Unsupported Waylogue archive version: \(version)"
        case let .duplicateJourney(id):
            return "Journey already exists: \(id.uuidString)"
        case let .journeyNotFound(id):
            return "Journey not found: \(id.uuidString)"
        }
    }
}

public actor OfflineJourneyStore {
    private let fileURL: URL
    private let fileManager: FileManager

    public init(
        fileURL: URL? = nil,
        fileManager: FileManager = .default
    ) {
        self.fileManager = fileManager
        self.fileURL = fileURL ?? Self.defaultFileURL(fileManager: fileManager)
    }

    public func load() throws -> [Journey] {
        guard fileManager.fileExists(atPath: fileURL.path) else {
            return []
        }

        let data = try Data(contentsOf: fileURL)
        return try Self.decoder.decode([Journey].self, from: data)
    }

    public func save(_ journeys: [Journey]) throws {
        let directory = fileURL.deletingLastPathComponent()
        try fileManager.createDirectory(
            at: directory,
            withIntermediateDirectories: true
        )

        let data = try Self.encoder.encode(journeys)
        try data.write(to: fileURL, options: .atomic)
    }

    public func add(_ journey: Journey) throws -> [Journey] {
        var journeys = try load()
        guard !journeys.contains(where: { $0.id == journey.id }) else {
            throw OfflineJourneyStoreError.duplicateJourney(journey.id)
        }
        journeys.append(journey)
        try save(journeys)
        return journeys
    }

    public func update(_ journey: Journey) throws -> [Journey] {
        var journeys = try load()
        guard let index = journeys.firstIndex(where: { $0.id == journey.id }) else {
            throw OfflineJourneyStoreError.journeyNotFound(journey.id)
        }

        journeys[index] = journey
        try save(journeys)
        return try load()
    }

    public func delete(id: Journey.ID) throws -> [Journey] {
        var journeys = try load()
        guard let index = journeys.firstIndex(where: { $0.id == id }) else {
            throw OfflineJourneyStoreError.journeyNotFound(id)
        }

        journeys.remove(at: index)
        try save(journeys)
        return try load()
    }

    public func exportArchive() throws -> Data {
        let archive = AtlasArchive(journeys: try load())
        return try Self.encoder.encode(archive)
    }

    public func importArchive(_ data: Data) throws -> [Journey] {
        let archive = try Self.decoder.decode(AtlasArchive.self, from: data)
        guard (1...AtlasArchive.currentFormatVersion).contains(archive.formatVersion) else {
            throw OfflineJourneyStoreError.unsupportedArchiveVersion(
                archive.formatVersion
            )
        }

        try save(archive.journeys)
        return try load()
    }

    private static func defaultFileURL(fileManager: FileManager) -> URL {
        let baseURL = fileManager.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        ).first ?? fileManager.temporaryDirectory

        return baseURL
            .appendingPathComponent("Waylogue", isDirectory: true)
            .appendingPathComponent("journeys.json", isDirectory: false)
    }

    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        return decoder
    }()

    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }()
}
