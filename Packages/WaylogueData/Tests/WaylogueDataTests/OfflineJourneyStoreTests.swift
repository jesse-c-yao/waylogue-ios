import Foundation
import Testing
@testable import WaylogueData

@Suite("Offline journey storage")
struct OfflineJourneyStoreTests {
    @Test("Journeys round-trip through the local store")
    func journeyRoundTrip() async throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        let fileURL = directory.appendingPathComponent("journeys.json")
        let store = OfflineJourneyStore(fileURL: fileURL)

        let journey = Journey(
            title: "Lisbon",
            destination: "Lisbon, Portugal",
            startDate: Date(timeIntervalSince1970: 1_700_000_000),
            endDate: Date(timeIntervalSince1970: 1_700_086_400),
            companions: ["Alex"]
        )

        let saved = try await store.add(journey)
        let loaded = try await store.load()

        #expect(saved == [journey])
        #expect(loaded == [journey])
    }

    @Test("Archive export can be imported")
    func archiveRoundTrip() async throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        let fileURL = directory.appendingPathComponent("journeys.json")
        let sourceStore = OfflineJourneyStore(fileURL: fileURL)
        let journey = Journey(
            title: "Kyoto",
            destination: "Kyoto, Japan",
            startDate: Date(timeIntervalSince1970: 1_710_000_000),
            endDate: Date(timeIntervalSince1970: 1_710_172_800)
        )

        _ = try await sourceStore.add(journey)
        let archive = try await sourceStore.exportArchive()

        let importURL = directory
            .deletingLastPathComponent()
            .appendingPathComponent(UUID().uuidString)
            .appendingPathComponent("imported.json")
        let destinationStore = OfflineJourneyStore(fileURL: importURL)
        let imported = try await destinationStore.importArchive(archive)

        #expect(imported == [journey])
    }
}
