import Foundation

/// Coordinates the Event Management Datastore and Service.
///
/// Every method either returns a value or throws `EventManagementError`, so a
/// caller handles five cases rather than every error type the layers underneath
/// might produce - while `inner` keeps the original cause reachable.
struct MainEventManagementRepository: EventManagementRepository {

    init(
        datastore: any EventManagementDatastore,
        service: any EventManagementService
    ) {
        self.datastore = datastore
        self.service = service
    }

    func createEvent(_ event: Event) async throws -> Event {
        guard !event.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw EventManagementError.invalidEventData(reason: "An event needs a name.")
        }

        let created = try await callService { try await service.createEvent(event) }

        try await callDatastore { try await datastore.save(created) }

        return created
    }

    func updateEvent(_ event: Event) async throws -> Event {
        // Existence is decided against the source of truth, not against whatever
        // the Service happens to remember.
        let existing = try await callDatastore { try await datastore.get(byId: event.id) }
        guard existing != nil else {
            throw EventManagementError.eventNotFound(id: event.id)
        }

        let updated = try await callService { try await service.updateEvent(event) }

        try await callDatastore { try await datastore.save(updated) }

        return updated
    }

    func deleteEvent(byId id: String) async throws {
        let existing = try await callDatastore { try await datastore.get(byId: id) }
        guard existing != nil else {
            throw EventManagementError.eventNotFound(id: id)
        }

        try await callService { try await service.deleteEvent(byId: id) }

        try await callDatastore { try await datastore.delete(byId: id) }
    }

    func getAllEvents() async throws -> [Event] {
        if try await callDatastore({ try await datastore.isPopulated() }) {
            return try await callDatastore { try await datastore.getAll() }
        }

        let remote = try await callService { try await service.getAllEvents() }

        // One write, not one per event: seeding through repeated single saves
        // rewrites the whole record each time and can drop a concurrent change.
        try await callDatastore { try await datastore.replaceAll(remote) }

        return try await callDatastore { try await datastore.getAll() }
    }

    func observeEvents() async -> AsyncStream<[Event]> {
        await datastore.changes()
    }

    // MARK: - Private

    /// Wraps a Service failure, letting cancellation and already-wrapped errors
    /// through untouched.
    ///
    /// Cancellation is not a service fault - it is the caller's own decision, and
    /// rewriting it as `.service` would make "the user left the screen" read as
    /// an outage in logs and in retry logic.
    private func callService<T>(_ work: () async throws -> T) async throws -> T {
        do {
            return try await work()
        } catch let error as CancellationError {
            throw error
        } catch let error as EventManagementError {
            throw error
        } catch {
            throw EventManagementError.service(inner: error)
        }
    }

    private func callDatastore<T>(_ work: () async throws -> T) async throws -> T {
        do {
            return try await work()
        } catch let error as CancellationError {
            throw error
        } catch let error as EventManagementError {
            throw error
        } catch {
            throw EventManagementError.datastore(inner: error)
        }
    }

    private let datastore: any EventManagementDatastore
    private let service: any EventManagementService
}
