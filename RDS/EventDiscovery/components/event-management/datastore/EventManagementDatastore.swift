import Foundation

/// Persists the user's events and is the single source of truth for them.
protocol EventManagementDatastore: Sendable {
    func get(byId id: String) async throws -> Event?
    func save(_ event: Event) async throws
    func delete(byId id: String) async throws
    func getAll() async throws -> [Event]

    /// Replaces the entire contents in one operation.
    ///
    /// Seeding from a Service must not be N separate saves: each one would
    /// rewrite the whole record, and a concurrent mutation part-way through
    /// would be overwritten by the next iteration.
    func replaceAll(_ events: [Event]) async throws

    /// Whether this store has ever been given contents.
    ///
    /// Without this, "the user has no events" and "we have never fetched" are
    /// both the empty array, and a Repository re-queries the Service forever for
    /// a user who genuinely has nothing.
    func isPopulated() async throws -> Bool

    /// Emits the full set of events whenever it changes, starting with the
    /// current contents.
    ///
    /// This is what stops two consumers of the same data from drifting apart:
    /// they observe one source of truth instead of each holding a copy that only
    /// refreshes when its own screen happens to reload.
    func changes() async -> AsyncStream<[Event]>

    func flush() async throws
}
