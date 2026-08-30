import Foundation

/// Types the generic `KeyedDatastore` to `Event`, and owns the in-flight request
/// bookkeeping for the component.
///
/// Whether the records live in memory, on disk, behind a time-to-live, or in a
/// two-level cache is decided by whatever `KeyedDatastore` the Dependency
/// Container injects here - none of it is visible to the Repository above.
actor MainEventSearchDatastore {

    init(coreDatastore: any KeyedDatastore) {
        self.coreDatastore = coreDatastore
    }

    private let coreDatastore: any KeyedDatastore
    private var inFlight: [String: Task<Event, Error>] = [:]
}

extension MainEventSearchDatastore: EventSearchDatastore {

    func get(byId id: String) async throws -> Event? {
        try await coreDatastore.get(with: id)
    }

    func save(_ event: Event, for id: String) async throws {
        try await coreDatastore.save(event, for: id)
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

        // Cleared whether the load succeeded or threw, so a failure does not
        // pin a poisoned task in the map for the life of the process.
        defer { inFlight[id] = nil }

        return try await task.value
    }

    func flush() async throws {
        try await coreDatastore.flush()
    }
}
