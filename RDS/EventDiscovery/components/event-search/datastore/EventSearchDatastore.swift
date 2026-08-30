import Foundation

public protocol EventSearchDatastore: Sendable {
    func get(byId id: String) async throws -> Event?

    /// Caches an event under the id that was *requested*.
    ///
    /// The id is explicit rather than read back off `event.id`. A backend that
    /// canonicalises ids, follows an alias, or returns a merged record hands back
    /// an event whose `id` differs from the one asked for - and keying on the
    /// returned value then files the answer under a key nobody will ever look up,
    /// so that request misses forever while the cache fills with unreachable
    /// entries.
    func save(_ event: Event, for id: String) async throws

    /// Runs `load` on behalf of every concurrent caller asking for the same id,
    /// executing it once.
    ///
    /// In-flight requests are state, and state belongs to the Datastore - a
    /// Repository is ephemeral and cannot hold them. The Repository still decides
    /// *what* loading means by supplying the closure; this only guarantees that N
    /// simultaneous cache misses produce one call, not N.
    func loadOnce(
        id: String,
        using load: @escaping @Sendable () async throws -> Event
    ) async throws -> Event

    func flush() async throws
}
