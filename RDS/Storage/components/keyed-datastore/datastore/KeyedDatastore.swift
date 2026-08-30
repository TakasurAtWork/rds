import Foundation

/// A generic, keyed store of `Codable` values.
///
/// Every method is `async` so that the backing mechanism (memory, file, keychain,
/// remote) can change without touching a single consumer. Conformances are
/// `Sendable` because a Datastore is the one long-lived, shared member of an RDS
/// triad: it is reachable from every task that holds a Repository built by the
/// owning Dependency Container.
public protocol KeyedDatastore: Sendable {
    func get<Key: Hashable & Sendable, Value: Codable & Sendable>(
        with key: Key
    ) async throws -> Value?

    func save<Key: Hashable & Sendable, Value: Codable & Sendable>(
        _ value: Value,
        for key: Key
    ) async throws

    /// Removes a single record. Removing an absent key is not an error.
    func remove<Key: Hashable & Sendable>(key: Key) async throws

    /// Drops every record. Exists so a Repository can honour an app-level cache
    /// invalidation (sign-out, account switch) without knowing how storage works.
    func flush() async throws
}
