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
}
