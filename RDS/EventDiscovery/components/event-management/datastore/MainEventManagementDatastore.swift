import Foundation

/// `EventManagementDatastore` over a generic `KeyedDatastore`.
///
/// Keeps one authoritative record - a map of id to event - rather than a
/// per-event record plus a separate list of all of them. Two records describing
/// the same thing is two sources of truth: the earlier design here could delete
/// an event from the list while leaving its individual record behind, so a later
/// `get(byId:)` resurrected it.
///
/// **On actor reentrancy.** An `actor` serialises each method body, not a
/// sequence of calls. Every `await` is a point where another task may enter, so
/// the obvious shape -
///
/// ```swift
/// var all = try await store.get(...)   // read
/// all.append(event)                    // modify
/// try await store.save(all, ...)       // write
/// ```
///
/// - is a lost update: two overlapping saves both read the same snapshot and the
/// second write erases the first event. Being inside an actor does not help,
/// because the actor is released at both awaits.
///
/// The read-modify-write is therefore split: `mutate` is **synchronous**, so no
/// other task can interleave between reading `index` and replacing it, and
/// persistence happens afterwards against a version stamp.
actor MainEventManagementDatastore {

    init(coreDatastore: any KeyedDatastore) {
        self.coreDatastore = coreDatastore
    }

    // MARK: - Private

    /// Loads the index once, coalescing concurrent first callers onto a single
    /// read. Without the shared `Task`, every caller that arrives during a cold
    /// read starts its own - the thundering herd a Datastore exists to prevent.
    private func hydratedIndex() async throws -> [String: Event] {
        if let index {
            return index
        }

        if let hydration {
            _ = try await hydration.value
            return index ?? [:]
        }

        let store = coreDatastore
        let key = Self.indexKey

        // The loaded value is installed *inside* the task, not in the calling
        // continuation. Assigning it after `await task.value` returns is another
        // lost-update race: the waiters resume first, apply their mutations, and
        // then the task's original caller overwrites `index` with the freshly
        // loaded snapshot, discarding every one of them.
        let task = Task<[String: Event]?, Error> {
            let stored: [String: Event]? = try await store.get(with: key)
            self.installHydrated(stored)
            return stored
        }
        hydration = task

        do {
            _ = try await task.value
            hydration = nil
        } catch {
            hydration = nil
            throw error
        }

        return index ?? [:]
    }

    /// Installs a loaded snapshot, but never over live state.
    private func installHydrated(_ stored: [String: Event]?) {
        guard index == nil else {
            return
        }
        index = stored ?? [:]
        hasStoredIndex = stored != nil
    }

    /// Applies a change to the in-memory index and returns the version it
    /// produced.
    ///
    /// Synchronous on purpose - this is the critical section. It contains no
    /// `await`, so a concurrent mutation cannot observe the index between the read
    /// and the write and cannot lose the change.
    private func mutate(_ change: (inout [String: Event]) -> Void) -> UInt64 {
        var current = index ?? [:]
        change(&current)
        index = current
        hasStoredIndex = true
        version &+= 1
        broadcast(current)
        return version
    }

    /// Writes the index, unless a newer mutation has already superseded this one.
    ///
    /// Skipping is safe because every write persists the whole index: a later
    /// version is a superset of this one, so the newest write carries this
    /// change too. Writing unconditionally would risk an older snapshot landing
    /// after a newer one and dropping events that are still in memory.
    private func persistIfCurrent(_ version: UInt64) async throws {
        guard version == self.version else {
            return
        }

        do {
            try await coreDatastore.save(index ?? [:], for: Self.indexKey)
        } catch {
            throw DatastoreError.writeError(key: Self.indexKey, inner: error)
        }
    }

    private func markEmptyAndUnfetched() {
        index = [:]
        hasStoredIndex = false
        version &+= 1
        broadcast([:])
    }

    private func broadcast(_ snapshot: [String: Event]) {
        let ordered = Self.ordered(snapshot)
        for continuation in observers.values {
            continuation.yield(ordered)
        }
    }

    private func removeObserver(_ id: UUID) {
        observers[id] = nil
    }

    private static func ordered(_ snapshot: [String: Event]) -> [Event] {
        snapshot.values.sorted { lhs, rhs in
            lhs.date == rhs.date ? lhs.id < rhs.id : lhs.date < rhs.date
        }
    }

    private static let indexKey = "event-management-index"

    private let coreDatastore: any KeyedDatastore
    private var index: [String: Event]?
    private var hasStoredIndex = false
    private var version: UInt64 = 0
    private var hydration: Task<[String: Event]?, Error>?
    private var observers: [UUID: AsyncStream<[Event]>.Continuation] = [:]
}

extension MainEventManagementDatastore: EventManagementDatastore {

    func get(byId id: String) async throws -> Event? {
        try await hydratedIndex()[id]
    }

    func save(_ event: Event) async throws {
        _ = try await hydratedIndex()
        let version = mutate { $0[event.id] = event }
        try await persistIfCurrent(version)
    }

    func delete(byId id: String) async throws {
        let snapshot = try await hydratedIndex()
        guard snapshot[id] != nil else {
            // Deleting something absent is the state the caller asked for.
            return
        }

        let version = mutate { $0[id] = nil }
        try await persistIfCurrent(version)
    }

    func getAll() async throws -> [Event] {
        Self.ordered(try await hydratedIndex())
    }

    func replaceAll(_ events: [Event]) async throws {
        _ = try await hydratedIndex()
        let version = mutate { snapshot in
            snapshot.removeAll()
            for event in events {
                snapshot[event.id] = event
            }
        }
        try await persistIfCurrent(version)
    }

    func isPopulated() async throws -> Bool {
        _ = try await hydratedIndex()
        return hasStoredIndex
    }

    func changes() async -> AsyncStream<[Event]> {
        let id = UUID()
        let ordered = Self.ordered((try? await hydratedIndex()) ?? [:])

        return AsyncStream { continuation in
            observers[id] = continuation
            continuation.yield(ordered)
            continuation.onTermination = { [weak self] _ in
                Task { await self?.removeObserver(id) }
            }
        }
    }

    func flush() async throws {
        markEmptyAndUnfetched()

        do {
            try await coreDatastore.remove(key: Self.indexKey)
        } catch {
            throw DatastoreError.flushError(inner: error)
        }
    }
}
