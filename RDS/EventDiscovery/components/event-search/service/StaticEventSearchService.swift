import Foundation
import CoreLocation

/// Stand-in `EventSearchService` returning a fixed catalogue.
///
/// Stateless, as a Service must be: the catalogue is a `let`, and nothing a
/// caller does changes what a later call sees. Any state belongs to the
/// Datastore, coordinated by the Repository.
struct StaticEventSearchService: EventSearchService {

    init(apiKeyProvider: any EventSearchAPIKeyProvider) {
        self.apiKeyProvider = apiKeyProvider
    }

    func getEvent(byId id: String) async throws -> Event {
        try await requireAPIKey()

        guard let event = catalogue.first(where: { $0.id == id }) else {
            // Reporting "not found" as some other event would make a caller's
            // wrong id indistinguishable from a right one.
            throw EventSearchError.notFound(id: id)
        }
        return event
    }

    func findEvents(near location: CLLocationCoordinate2D) async throws -> [Event] {
        try await requireAPIKey()

        let origin = CLLocation(latitude: location.latitude, longitude: location.longitude)
        return catalogue.filter { event in
            let candidate = CLLocation(latitude: event.latitude, longitude: event.longitude)
            return origin.distance(from: candidate) <= Self.searchRadiusInMetres
        }
    }

    // MARK: - Private

    /// Demonstrates the Provider contract end to end: the framework declares it
    /// needs a key, and refuses to pretend a request succeeded without one.
    private func requireAPIKey() async throws {
        let key = await apiKeyProvider.getEventSearchAPIKey()
        guard !key.isEmpty else {
            throw EventSearchError.missingAPIKey
        }
    }

    private static let searchRadiusInMetres: CLLocationDistance = 50_000

    private let apiKeyProvider: any EventSearchAPIKeyProvider

    private let catalogue: [Event] = [
        Event(
            id: "evt123",
            name: "Tech Conference 2024",
            location: "San Francisco",
            date: Date(timeIntervalSince1970: 1_735_689_600),
            latitude: 37.7749,
            longitude: -122.4194
        ),
        Event(
            id: "evt456",
            name: "Art Gallery Opening",
            location: "Oakland",
            date: Date(timeIntervalSince1970: 1_735_776_000),
            latitude: 37.8044,
            longitude: -122.2712
        ),
        Event(
            id: "evt789",
            name: "Community Food Festival",
            location: "Berkeley",
            date: Date(timeIntervalSince1970: 1_735_862_400),
            latitude: 37.8715,
            longitude: -122.2730
        ),
    ]
}
