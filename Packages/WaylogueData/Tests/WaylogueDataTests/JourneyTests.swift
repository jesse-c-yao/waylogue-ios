import Foundation
import Testing
@testable import WaylogueData

@Suite("Journey fields and migration")
struct JourneyTests {
    private func day(_ text: String) throws -> JourneyDay {
        try JSONDecoder().decode(JourneyDay.self, from: Data("\"\(text)\"".utf8))
    }

    @Test("Only the country and city are required")
    func location() {
        var trip = Journey(destination: "Tokyo")
        #expect(!trip.hasLocation)
        trip.countryCode = "JPN"
        #expect(trip.hasLocation)
        #expect(trip.startDate == nil && trip.endDate == nil)
        #expect(trip.title == "JPN – Tokyo")
        trip.destination = "   "
        #expect(!trip.hasLocation)
    }

    @Test("Singapore appears once, including across languages")
    func cityState() throws {
        var trip = Journey(destination: "Singapore", countryCode: "SGP", countryCodeAlpha2: "SG")
        let country = try #require(trip.countryName)
        #expect(trip.title == country)
        trip.destination = "新加坡"
        trip.endDate = try day("2026-02-01")
        #expect(trip.title == country + " – 2026-02-01")
    }

    @Test("Automatic titles track dates and places until renamed")
    func editing() throws {
        var trip = Journey(destination: "Tokyo", countryCode: "JPN")
        let id = trip.id
        trip.startDate = try day("2024-02-29")
        #expect(trip.title == "JPN – Tokyo – 2024-02-29")
        trip.endDate = trip.startDate
        #expect(trip.dateText == "2024-02-29")
        trip.endDate = try day("2024-03-01")
        trip.destination = "Kyoto"
        trip = try JSONDecoder().decode(Journey.self, from: JSONEncoder().encode(trip))
        #expect(trip.title == "JPN – Kyoto – 2024-02-29 – 2024-03-01")
        trip.title = "My spring trip"
        trip = try JSONDecoder().decode(Journey.self, from: JSONEncoder().encode(trip))
        trip.destination = "Osaka"
        trip.startDate = nil
        #expect(trip.title == "My spring trip")
        #expect(trip.id == id)
        trip.customTitle = nil
        #expect(trip.title == "JPN – Osaka – 2024-03-01")
    }

    @Test("Day values round-trip without time zones and validate calendar order")
    func dates() throws {
        let leap = try day("2024-02-29")
        for offset in [-10, 14] {
            let zone = try #require(TimeZone(secondsFromGMT: offset * 3600))
            let date = try #require(leap.date(in: zone))
            #expect(JourneyDay(date, timeZone: zone) == leap)
        }
        #expect(throws: DecodingError.self) { try day("2023-02-29") }
        var trip = Journey(destination: "Tokyo")
        trip.endDate = leap
        #expect(trip.hasValidDates)
        trip.startDate = try day("2024-03-01")
        #expect(!trip.hasValidDates)
    }

    @Test("Legacy archives retain dates, custom title, city ID, cover bytes, UUID and creation time")
    func migrate() async throws {
        let old = """
        {"formatVersion":1,"exportedAt":1000,"journeys":[{
            "id":"FF5388E9-CC63-432F-8D7C-1B9F06F4BAD1","title":"My Tokyo",
            "destination":"Tokyo","countryCode":"JPN","countryCodeAlpha2":"JP","cityCode":"gn:1850147",
            "startDate":1000,"endDate":87400,"createdAt":300,"coverImageData":"AQID",
            "companions":["Sam"],"notes":"Festival"
        }]}
        """
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let store = OfflineJourneyStore(fileURL: url)
        let imported = try await store.importArchive(Data(old.utf8))
        var trip = try #require(imported.first)
        #expect(trip.id.uuidString == "FF5388E9-CC63-432F-8D7C-1B9F06F4BAD1")
        #expect(trip.createdAt == Date(timeIntervalSinceReferenceDate: 300))
        #expect(trip.startDate == JourneyDay(Date(timeIntervalSinceReferenceDate: 1000)))
        #expect(trip.endDate == JourneyDay(Date(timeIntervalSinceReferenceDate: 87400)))
        #expect(trip.cityCode == "gn:1850147")
        #expect(trip.coverImageData == Data([1, 2, 3]))
        #expect(trip.companions == ["Sam"] && trip.notes == "Festival")
        #expect(trip.article == nil && trip.photoIDs == nil && trip.videoIDs == nil)
        trip.startDate = nil
        trip.endDate = nil
        trip.article = "Longer story\nSecond paragraph"
        trip.photoIDs = ["photo-A"]
        trip.videoIDs = ["video-B"]
        #expect(trip.title == "My Tokyo")
        _ = try await store.update(trip)
        let archive = try await store.exportArchive()
        #expect(try JSONDecoder().decode(AtlasArchive.self, from: archive).formatVersion == 2)
        let restored = try await store.importArchive(archive)
        #expect(restored == [trip])
    }

    @Test("One city key groups translations and repeat visits without merging countries or namesakes")
    func visits() {
        let first = JourneyCityID(country: "JPN", cityID: "gn:1850147", name: "Tokyo")
        let repeatVisit = JourneyCityID(country: "jpn", cityID: "gn:1850147", name: "东京")
        let other = JourneyCityID(country: "JPN", cityID: "another-id", name: "Tokyo")
        #expect(Set([first, repeatVisit, other]).count == 2)
        let named = JourneyCityID(country: "BRA", cityID: nil, name: "São Paulo")
        #expect(named == JourneyCityID(country: "BRA", cityID: nil, name: " sao-paulo "))
        #expect(named != JourneyCityID(country: "USA", cityID: nil, name: "Sao Paulo"))
    }

    @Test("Preview uses the latest known visit, breaking undated ties by creation time")
    func preview() throws {
        let old = Journey(destination: "Singapore", createdAt: Date(timeIntervalSince1970: 5))
        var recent = Journey(destination: "Singapore", createdAt: Date(timeIntervalSince1970: 10))
        #expect(Journey.latestVisit(in: []) == nil)
        #expect(Journey.latestVisit(in: [recent, old])?.id == recent.id)
        var dated = old
        dated.endDate = try day("2024-12-12")
        #expect(Journey.latestVisit(in: [dated, recent])?.id == dated.id)
        recent.startDate = try day("2025-04-03")
        #expect(Journey.latestVisit(in: [recent, dated])?.id == recent.id)
    }

    @Test("Duration counts calendar days including both endpoints and omits unknown dates")
    func duration() throws {
        var trip = Journey(destination: "Kyoto", countryCode: "JPN")
        #expect(trip.durationDays == nil)
        trip.startDate = try day("2024-02-28")
        #expect(trip.durationDays == nil)
        trip.endDate = trip.startDate
        #expect(trip.durationDays == 1)
        trip.endDate = try day("2024-03-01")
        #expect(trip.durationDays == 3)
        trip.startDate = try day("2024-03-02")
        #expect(trip.durationDays == nil)
        trip.startDate = nil
        #expect(trip.durationDays == nil)
    }

    @Test("Quick create commits once and continued editing updates the same UUID")
    func createAndContinue() async throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let store = OfflineJourneyStore(fileURL: url)
        var draft = Journey(destination: "Kyoto", notes: "Evening", countryCode: "JPN")
        let saved = try await store.add(draft)
        #expect(saved == [draft])
        do {
            _ = try await store.add(draft)
            Issue.record("Duplicate creation should fail")
        } catch OfflineJourneyStoreError.duplicateJourney(let id) {
            #expect(id == draft.id)
        }
        draft.article = "An evening walk"
        let edited = try await store.update(draft)
        #expect(edited == [draft])
        #expect(edited.first?.id == saved.first?.id)
        #expect(edited.first?.createdAt == saved.first?.createdAt)
    }
}
