import Testing
import Foundation
@testable import RDS

@Suite("Event Management Repository")
struct EventManagementRepositoryTests {

    @Test("Creating an event persists what the service returned")
    func createPersistsServiceResult() async throws {
        let submitted = EventFixture.make(id: "local-id", name: "Launch Party")
        let assigned = EventFixture.make(id: "server-id", name: "Launch Party")
        let datastore = MainEventManagementDatastore(coreDatastore: FakeKeyedDatastore())
        let service = FakeEventManagementService()
        await service.returnOnCreate(assigned)
        let repository = MainEventManagementRepository(datastore: datastore, service: service)

        let created = try await repository.createEvent(submitted)

        #expect(created == assigned)
        #expect(try await datastore.get(byId: "server-id") == assigned)
    }

    /// The error case existed in the enum but was never thrown by anything.
    @Test("Creating an event with a blank name is rejected before the service is called")
    func createRejectsBlankName() async throws {
        let service = FakeEventManagementService()
        let repository = MainEventManagementRepository(
            datastore: MainEventManagementDatastore(coreDatastore: FakeKeyedDatastore()),
            service: service
        )

        let thrown = await #expect(throws: EventManagementError.self) {
            try await repository.createEvent(EventFixture.make(name: "   "))
        }

        guard case .invalidEventData = try #require(thrown) else {
            Issue.record("expected .invalidEventData, got \(String(describing: thrown))")
            return
        }
        #expect(await service.creates() == 0)
    }

    /// Regression: existence used to be decided by the Service's own in-memory
    /// array, which emptied on every launch - so editing an event that was sitting
    /// on disk failed with "not found".
    @Test("Updating an event is judged against the datastore, not the service")
    func updateChecksDatastore() async throws {
        let event = EventFixture.make(id: "evt-1")
        let datastore = MainEventManagementDatastore(coreDatastore: FakeKeyedDatastore())
        try await datastore.save(event)
        // A freshly constructed service knows nothing about this event.
        let repository = MainEventManagementRepository(
            datastore: datastore,
            service: FakeEventManagementService()
        )

        let updated = try await repository.updateEvent(
            EventFixture.make(id: "evt-1", name: "Renamed")
        )

        #expect(updated.name == "Renamed")
        #expect(try await datastore.get(byId: "evt-1")?.name == "Renamed")
    }

    @Test("Updating an unknown event reports eventNotFound")
    func updateUnknownFails() async throws {
        let repository = MainEventManagementRepository(
            datastore: MainEventManagementDatastore(coreDatastore: FakeKeyedDatastore()),
            service: FakeEventManagementService()
        )

        let thrown = await #expect(throws: EventManagementError.self) {
            try await repository.updateEvent(EventFixture.make(id: "ghost"))
        }

        guard case .eventNotFound(let id) = try #require(thrown) else {
            Issue.record("expected .eventNotFound, got \(String(describing: thrown))")
            return
        }
        #expect(id == "ghost")
    }

    @Test("Deleting removes the event locally")
    func deleteRemovesLocally() async throws {
        let datastore = MainEventManagementDatastore(coreDatastore: FakeKeyedDatastore())
        try await datastore.save(EventFixture.make(id: "evt-1"))
        let repository = MainEventManagementRepository(
            datastore: datastore,
            service: FakeEventManagementService()
        )

        try await repository.deleteEvent(byId: "evt-1")

        #expect(try await datastore.get(byId: "evt-1") == nil)
    }

    /// Regression: an empty-but-fetched store looked identical to a cold one, so
    /// a user with no events hit the service on every read forever.
    @Test("A user with no events is not re-fetched on every read")
    func emptyResultIsNotRefetched() async throws {
        let datastore = MainEventManagementDatastore(coreDatastore: FakeKeyedDatastore())
        let service = FakeEventManagementService(remoteEvents: [])
        let repository = MainEventManagementRepository(datastore: datastore, service: service)

        _ = try await repository.getAllEvents()
        _ = try await repository.getAllEvents()
        _ = try await repository.getAllEvents()

        #expect(await service.getAlls() == 1)
    }

    @Test("Seeding from the service happens in a single write")
    func seedingWritesOnce() async throws {
        let core = FakeKeyedDatastore()
        let service = FakeEventManagementService(remoteEvents: [
            EventFixture.make(id: "a"),
            EventFixture.make(id: "b"),
            EventFixture.make(id: "c"),
        ])
        let repository = MainEventManagementRepository(
            datastore: MainEventManagementDatastore(coreDatastore: core),
            service: service
        )

        let events = try await repository.getAllEvents()

        #expect(events.count == 3)
        #expect(await core.writes() == 1)
    }

    @Test("A service failure surfaces as EventManagementError.service")
    func serviceFailureIsWrapped() async throws {
        struct Transport: Error {}
        let service = FakeEventManagementService()
        await service.fail(with: Transport())
        let repository = MainEventManagementRepository(
            datastore: MainEventManagementDatastore(coreDatastore: FakeKeyedDatastore()),
            service: service
        )

        let thrown = await #expect(throws: EventManagementError.self) {
            try await repository.getAllEvents()
        }

        guard case .service(let inner) = try #require(thrown) else {
            Issue.record("expected .service, got \(String(describing: thrown))")
            return
        }
        #expect(inner is Transport)
    }

    @Test("Two consumers of the same repository see the same list")
    func observersStayInStep() async throws {
        let datastore = MainEventManagementDatastore(coreDatastore: FakeKeyedDatastore())
        let repository = MainEventManagementRepository(
            datastore: datastore,
            service: FakeEventManagementService()
        )

        let first = await repository.observeEvents()
        let second = await repository.observeEvents()
        var firstIterator = first.makeAsyncIterator()
        var secondIterator = second.makeAsyncIterator()
        _ = await firstIterator.next()
        _ = await secondIterator.next()

        _ = try await repository.createEvent(EventFixture.make(id: "evt-1"))

        #expect(await firstIterator.next()?.count == 1)
        #expect(await secondIterator.next()?.count == 1)
    }
}
