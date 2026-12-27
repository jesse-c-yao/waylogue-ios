import Foundation
import WaylogueData

struct LocalMember: Codable, Identifiable {
    let id: UUID
    var name: String
    var relationship: String?
    init(id: UUID = UUID(), name: String, relationship: String? = nil) {
        self.id = id
        self.name = name
        self.relationship = relationship
    }
}

struct LocalProfile: Codable {
    var id: UUID = UUID()
    var members: [LocalMember] = []
    var displayName: String?
    var homeCountry = MapCountry(id: "CHN", alpha2: "CN", name: "China", latitude: 35, longitude: 105) {
        didSet {
            if oldValue.alpha2 != homeCountry.alpha2 { homeCityID = nil }
        }
    }
    var homeCityID: String?
    var homeCity: AtlasCity? {
        homeCityID.flatMap { GlobalAtlas.city(id: $0, in: homeCountry.alpha2) }
    }

    var familyMembers: [String] = []

    static let key = "waylogue.localProfile"

    static func load() -> LocalProfile {
        let defaults = UserDefaults.standard
        guard let data = defaults.data(forKey: key) else {
            let profile = LocalProfile()
            if let encoded = try? JSONEncoder().encode(profile) { defaults.set(encoded, forKey: key) }
            return profile
        }
        guard var object = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return LocalProfile() }
        var changed = false
        if object["id"] == nil { object["id"] = UUID().uuidString; changed = true }
        if object["members"] == nil {
            object["members"] = (object["familyMembers"] as? [String] ?? []).map { ["id": UUID().uuidString, "name": $0] }
            changed = true
        }
        guard let migrated = try? JSONSerialization.data(withJSONObject: object),
              let profile = try? JSONDecoder().decode(Self.self, from: migrated) else { return LocalProfile() }
        if changed { defaults.set(migrated, forKey: key) }
        return profile
    }
}

@MainActor
final class AppModel: ObservableObject {
    @Published private(set) var journeys: [Journey] = []
    @Published var errorMessage: String?

    @Published private(set) var profile = LocalProfile.load()

    func saveProfile(_ updated: LocalProfile) throws {
        let data = try JSONEncoder().encode(updated)
        UserDefaults.standard.set(data, forKey: LocalProfile.key)
        profile = updated
    }

    private let store: OfflineJourneyStore

    init(store: OfflineJourneyStore = OfflineJourneyStore()) {
        self.store = store
    }

    func load() async {
        do {
            journeys = try await store.load()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func add(_ journey: Journey) async throws {
        journeys = try await store.add(journey)
    }

    func update(_ journey: Journey) async throws {
        journeys = try await store.update(journey)
    }

    func delete(_ journey: Journey) async -> Bool {
        do {
            journeys = try await store.delete(id: journey.id)
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    func exportArchive() async -> Data? {
        do {
            return try await store.exportArchive()
        } catch {
            errorMessage = error.localizedDescription
            return nil
        }
    }

    func importArchive(_ data: Data) async -> Bool {
        do {
            journeys = try await store.importArchive(data)
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }
}
