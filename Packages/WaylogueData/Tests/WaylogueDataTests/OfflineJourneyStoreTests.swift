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
            countryCode: "PRT",
            countryCodeAlpha2: "PT"
        )

        let saved = try await store.add(journey)
        let loaded = try await store.load()

        #expect(saved == [journey])
        #expect(loaded == [journey])
    }

    @Test("City records do not store coordinates")
    func cityRecordEncoding() throws {
        let journey = Journey(
            title: "Kyoto visit",
            destination: "Kyoto",
            startDate: Date(),
            endDate: Date(),
            countryCode: "JPN",
            countryCodeAlpha2: "JP"
        )
        let data = try JSONEncoder().encode(journey)
        let object = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(object["latitude"] == nil)
        #expect(object["longitude"] == nil)
        #expect(object["destination"] as? String == "Kyoto")
        #expect(try JSONDecoder().decode(Journey.self, from: data) == journey)
    }

    @Test("City identifiers survive archive encoding and older records remain readable")
    func cityIdentifierEncoding() throws {
        let journey = Journey(
            title: "Xi'an", destination: "西安市", startDate: Date(), endDate: Date(),
            countryCode: "CHN", countryCodeAlpha2: "CN", cityCode: "610100"
        )
        let data = try JSONEncoder().encode(journey)
        #expect(try JSONDecoder().decode(Journey.self, from: data).cityCode == "610100")
        var oldRecord = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        oldRecord.removeValue(forKey: "cityCode")
        let oldData = try JSONSerialization.data(withJSONObject: oldRecord)
        #expect(try JSONDecoder().decode(Journey.self, from: oldData).cityCode == nil)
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
        journey.countryCode = "JPN"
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
            countryCode: "JPN"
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
