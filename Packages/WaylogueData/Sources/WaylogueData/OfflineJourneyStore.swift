import Foundation

public enum OfflineJourneyStoreError: Error, LocalizedError {
    case unsupportedArchiveVersion(Int)

    public var errorDescription: String? {
        switch self {
        case let .unsupportedArchiveVersion(version):
            return "Unsupported Waylogue archive version: \(version)"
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
        journeys.append(journey)
        journeys.sort { $0.startDate > $1.startDate }
        try save(journeys)
        return journeys
    }

    public func exportArchive() throws -> Data {
        let archive = AtlasArchive(journeys: try load())
        return try Self.encoder.encode(archive)
    }

    public func importArchive(_ data: Data) throws -> [Journey] {
        let archive = try Self.decoder.decode(AtlasArchive.self, from: data)
        guard archive.formatVersion == AtlasArchive.currentFormatVersion else {
            throw OfflineJourneyStoreError.unsupportedArchiveVersion(
                archive.formatVersion
            )
        }

        let journeys = archive.journeys.sorted { $0.startDate > $1.startDate }
        try save(journeys)
        return journeys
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
