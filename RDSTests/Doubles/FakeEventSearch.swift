import Foundation
import CoreLocation
@testable import RDS

actor FakeEventSearchDatastore: EventSearchDatastore {

    init() {}

    func get(byId id: String) async throws -> Event? {
        await Task.yield()
        readCount += 1
        if let readError {
            throw readError
        }
        return stored[id]
    }

    func save(_ event: Event, for id: String) async throws {
        await Task.yield()
        writeCount += 1
        if let writeError {
            throw writeError
        }
        stored[id] = event
    }

    func loadOnce(
        id: String,
        using load: @escaping @Sendable () async throws -> Event
    ) async throws -> Event {
        if let existing = inFlight[id] {
            return try await existing.value
        }
        let task = Task { try await load() }
        inFlight[id] = task
        defer { inFlight[id] = nil }
        return try await task.value
    }

    func flush() async throws {
        stored.removeAll()
    }

    // MARK: - Test control

    func seed(_ event: Event, for id: String) {
        stored[id] = event
    }

    func storedEvent(for id: String) -> Event? {
        stored[id]
    }

    func failReads(with error: Error) {
        readError = error
    }

    func failWrites(with error: Error) {
        writeError = error
    }

    func reads() -> Int { readCount }
    func writes() -> Int { writeCount }

    private var stored: [String: Event] = [:]
    private var inFlight: [String: Task<Event, Error>] = [:]
    private var readError: Error?
    private var writeError: Error?
    private var readCount = 0
    private var writeCount = 0
}

actor FakeEventSearchService: EventSearchService {

    init(events: [Event]) {
        self.events = events
    }

    func getEvent(byId id: String) async throws -> Event {
        callCount += 1
        // A real network call suspends; without one, concurrent callers would
        // never overlap and a coalescing test would pass vacuously.
        try? await Task.sleep(nanoseconds: 10_000_000)

        if let error {
            throw error
        }
        if let override = returnedEvent {
            return override
        }
        guard let event = events.first(where: { $0.id == id }) else {
            throw EventSearchError.notFound(id: id)
        }
        return event
    }

    func findEvents(near location: CLLocationCoordinate2D) async throws -> [Event] {
        callCount += 1
        if let error {
            throw error
        }
        return events
    }

    // MARK: - Test control

    func fail(with error: Error) {
        self.error = error
    }

    /// Makes the service answer any id with this event, modelling a backend that
    /// canonicalises or aliases ids.
    func alwaysReturn(_ event: Event) {
        returnedEvent = event
    }

    func calls() -> Int { callCount }

    private let events: [Event]
    private var error: Error?
    private var returnedEvent: Event?
    private var callCount = 0
}
