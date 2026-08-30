import Foundation
@testable import RDS

actor FakeEventManagementService: EventManagementService {

    init(remoteEvents: [Event] = []) {
        self.remoteEvents = remoteEvents
    }

    func createEvent(_ event: Event) async throws -> Event {
        createCount += 1
        if let error { throw error }
        return createdEventOverride ?? event
    }

    func updateEvent(_ event: Event) async throws -> Event {
        updateCount += 1
        if let error { throw error }
        return event
    }

    func deleteEvent(byId id: String) async throws {
        deleteCount += 1
        if let error { throw error }
    }

    func getAllEvents() async throws -> [Event] {
        getAllCount += 1
        if let error { throw error }
        return remoteEvents
    }

    // MARK: - Test control

    func fail(with error: Error) { self.error = error }
    func returnOnCreate(_ event: Event) { createdEventOverride = event }

    func creates() -> Int { createCount }
    func updates() -> Int { updateCount }
    func deletes() -> Int { deleteCount }
    func getAlls() -> Int { getAllCount }

    private let remoteEvents: [Event]
    private var error: Error?
    private var createdEventOverride: Event?
    private var createCount = 0
    private var updateCount = 0
    private var deleteCount = 0
    private var getAllCount = 0
}
