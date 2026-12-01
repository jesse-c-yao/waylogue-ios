import Foundation
import WaylogueData

@MainActor
final class AppModel: ObservableObject {
    @Published private(set) var journeys: [Journey] = []
    @Published var errorMessage: String?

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

    func add(_ journey: Journey) async {
        do {
            journeys = try await store.add(journey)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func update(_ journey: Journey) async {
        do {
            journeys = try await store.update(journey)
        } catch {
            errorMessage = error.localizedDescription
        }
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
