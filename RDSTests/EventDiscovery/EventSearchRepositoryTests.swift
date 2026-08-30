import Testing
import Foundation
import CoreLocation
@testable import RDS

@Suite("Event Search Repository")
struct EventSearchRepositoryTests {

    @Test("A cached event is returned without touching the service")
    func cacheHitSkipsService() async throws {
        let event = EventFixture.make(id: "evt-1")
        let datastore = FakeEventSearchDatastore()
        await datastore.seed(event, for: "evt-1")
        let service = FakeEventSearchService(events: [event])
        let repository = makeRepository(datastore: datastore, service: service)

        let result = try await repository.getEvent(byId: "evt-1")

        #expect(result == event)
        #expect(await service.calls() == 0)
    }

    @Test("A miss fetches from the service and caches the result")
    func missFetchesAndCaches() async throws {
        let event = EventFixture.make(id: "evt-1")
        let datastore = FakeEventSearchDatastore()
        let service = FakeEventSearchService(events: [event])
        let repository = makeRepository(datastore: datastore, service: service)

        let result = try await repository.getEvent(byId: "evt-1")

        #expect(result == event)
        #expect(await service.calls() == 1)
        #expect(await datastore.storedEvent(for: "evt-1") == event)
    }

    /// Regression: the cache used to be keyed off the returned event's own id, so
    /// a backend that answers with a canonicalised id filed the answer under a key
    /// nobody would look up - and the requested id missed forever.
    @Test("An event is cached under the id that was requested, not the id returned")
    func cachesUnderRequestedId() async throws {
        let canonical = EventFixture.make(id: "evt-canonical")
        let datastore = FakeEventSearchDatastore()
        let service = FakeEventSearchService(events: [])
        await service.alwaysReturn(canonical)
        let repository = makeRepository(datastore: datastore, service: service)

        _ = try await repository.getEvent(byId: "evt-alias")

        #expect(await datastore.storedEvent(for: "evt-alias") == canonical)

        // The second request must now be a cache hit.
        _ = try await repository.getEvent(byId: "evt-alias")
        #expect(await service.calls() == 1)
    }

    /// Regression: N concurrent cold-cache callers used to produce N service calls.
    @Test("Concurrent requests for the same id share one service call")
    func concurrentRequestsAreCoalesced() async throws {
        let event = EventFixture.make(id: "evt-1")
        let datastore = FakeEventSearchDatastore()
        let service = FakeEventSearchService(events: [event])
        let repository = makeRepository(datastore: datastore, service: service)

        await withTaskGroup(of: Void.self) { group in
            for _ in 0..<10 {
                group.addTask {
                    _ = try? await repository.getEvent(byId: "evt-1")
                }
            }
        }

        #expect(await service.calls() == 1)
    }

    @Test("A service failure surfaces as EventSearchError.service with the cause attached")
    func serviceFailureIsWrapped() async throws {
        struct Transport: Error {}
        let datastore = FakeEventSearchDatastore()
        let service = FakeEventSearchService(events: [])
        await service.fail(with: Transport())
        let repository = makeRepository(datastore: datastore, service: service)

        let thrown = await #expect(throws: EventSearchError.self) {
            try await repository.getEvent(byId: "evt-1")
        }

        guard case .service(let inner) = try #require(thrown) else {
            Issue.record("expected .service, got \(String(describing: thrown))")
            return
        }
        #expect(inner is Transport)
    }

    @Test("Cancellation reaches the caller unwrapped")
    func cancellationIsNotWrapped() async throws {
        let datastore = FakeEventSearchDatastore()
        let service = FakeEventSearchService(events: [])
        await service.fail(with: CancellationError())
        let repository = makeRepository(datastore: datastore, service: service)

        await #expect(throws: CancellationError.self) {
            try await repository.getEvent(byId: "evt-1")
        }
    }

    @Test("A cache write failure still returns the fetched event, and is reported")
    func writeFailureDoesNotFailTheCall() async throws {
        struct DiskFull: Error {}
        let event = EventFixture.make(id: "evt-1")
        let datastore = FakeEventSearchDatastore()
        await datastore.failWrites(with: DiskFull())
        let service = FakeEventSearchService(events: [event])
        let logProvider = RecordingLoggingProvider()
        let repository = makeRepository(datastore: datastore, service: service, logProvider: logProvider)

        let result = try await repository.getEvent(byId: "evt-1")

        #expect(result == event)
        #expect(await logProvider.recordedWarnings().count == 1)
    }

    @Test("A cache read failure falls through to the service, and is reported")
    func readFailureFallsThrough() async throws {
        struct Corrupt: Error {}
        let event = EventFixture.make(id: "evt-1")
        let datastore = FakeEventSearchDatastore()
        await datastore.failReads(with: Corrupt())
        let service = FakeEventSearchService(events: [event])
        let logProvider = RecordingLoggingProvider()
        let repository = makeRepository(datastore: datastore, service: service, logProvider: logProvider)

        let result = try await repository.getEvent(byId: "evt-1")

        #expect(result == event)
        #expect(await logProvider.recordedWarnings().isEmpty == false)
    }

    @Test("Searching nearby passes straight through to the service")
    func findEventsPassesThrough() async throws {
        let events = [EventFixture.make(id: "a"), EventFixture.make(id: "b")]
        let repository = makeRepository(
            datastore: FakeEventSearchDatastore(),
            service: FakeEventSearchService(events: events)
        )

        let result = try await repository.findEvents(
            near: CLLocationCoordinate2D(latitude: 37.7749, longitude: -122.4194)
        )

        #expect(result.count == 2)
    }

    // MARK: - Helpers

    private func makeRepository(
        datastore: any EventSearchDatastore,
        service: any EventSearchService,
        logProvider: any LoggingProvider = RecordingLoggingProvider()
    ) -> any EventSearchRepository {
        MainEventSearchRepository(
            datastore: datastore,
            service: service,
            logProvider: logProvider
        )
    }
}
