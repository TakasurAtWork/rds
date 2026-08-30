import Testing
import Foundation
import CoreLocation
@testable import RDS

@Suite("Static Event Search Service")
struct StaticEventSearchServiceTests {

    @Test("A missing API key is refused rather than silently ignored")
    func missingKeyIsRefused() async throws {
        let service = StaticEventSearchService(
            apiKeyProvider: StubEventSearchAPIKeyProvider(key: "")
        )

        let thrown = await #expect(throws: EventSearchError.self) {
            try await service.getEvent(byId: "evt123")
        }

        guard case .missingAPIKey = try #require(thrown) else {
            Issue.record("expected .missingAPIKey, got \(String(describing: thrown))")
            return
        }
    }

    /// Regression: an unknown id used to return an unrelated event, so a wrong id
    /// was indistinguishable from a right one.
    @Test("An unknown id reports notFound")
    func unknownIdReportsNotFound() async throws {
        let service = makeService()

        let thrown = await #expect(throws: EventSearchError.self) {
            try await service.getEvent(byId: "does-not-exist")
        }

        guard case .notFound(let id) = try #require(thrown) else {
            Issue.record("expected .notFound, got \(String(describing: thrown))")
            return
        }
        #expect(id == "does-not-exist")
    }

    @Test("A known id returns that event")
    func knownIdReturnsEvent() async throws {
        let event = try await makeService().getEvent(byId: "evt123")
        #expect(event.id == "evt123")
    }

    /// Regression: the location argument used to be ignored entirely, so every
    /// search returned the whole catalogue.
    @Test("Searching near a distant location returns nothing")
    func searchRespectsDistance() async throws {
        let london = CLLocationCoordinate2D(latitude: 51.5072, longitude: -0.1276)
        let results = try await makeService().findEvents(near: london)
        #expect(results.isEmpty)
    }

    @Test("Searching near the catalogue returns its events")
    func searchFindsNearbyEvents() async throws {
        let sanFrancisco = CLLocationCoordinate2D(latitude: 37.7749, longitude: -122.4194)
        let results = try await makeService().findEvents(near: sanFrancisco)
        #expect(results.isEmpty == false)
    }

    private func makeService() -> StaticEventSearchService {
        StaticEventSearchService(
            apiKeyProvider: StubEventSearchAPIKeyProvider(key: "test-key")
        )
    }
}
