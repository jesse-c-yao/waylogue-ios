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
            companions: ["Alex"],
            latitude: 38.7223,
            longitude: -9.1393
        )

        let saved = try await store.add(journey)
        let loaded = try await store.load()

        #expect(saved == [journey])
        #expect(loaded == [journey])
    }

    @Test("Journey updates and deletions persist")
    func journeyUpdateAndDelete() async throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        let fileURL = directory.appendingPathComponent("journeys.json")
        let store = OfflineJourneyStore(fileURL: fileURL)

        var journey = Journey(
            title: "Osaka",
            destination: "Osaka, Japan",
            startDate: Date(timeIntervalSince1970: 1_720_000_000),
            endDate: Date(timeIntervalSince1970: 1_720_172_800)
        )

        _ = try await store.add(journey)

        journey.title = "Osaka and Kyoto"
        journey.notes = "Updated locally."
        journey.latitude = 34.6937
        journey.longitude = 135.5023
        let updated = try await store.update(journey)
        #expect(updated == [journey])

        let remaining = try await store.delete(id: journey.id)
        #expect(remaining.isEmpty)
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
            endDate: Date(timeIntervalSince1970: 1_710_172_800),
            latitude: 35.0116,
            longitude: 135.7681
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

    @Test("Journeys created before coordinates existed still decode")
    func legacyJourneyDecoding() throws {
        let json = """
        {
          "id": "3F2504E0-4F89-41D3-9A0C-0305E82C3301",
          "title": "Legacy journey",
          "destination": "Hong Kong",
          "startDate": 0,
          "endDate": 86400,
          "companions": [],
          "notes": "",
          "createdAt": 0
        }
        """

        let journey = try JSONDecoder().decode(
            Journey.self,
            from: Data(json.utf8)
        )

        #expect(journey.latitude == nil)
        #expect(journey.longitude == nil)
    }
}
