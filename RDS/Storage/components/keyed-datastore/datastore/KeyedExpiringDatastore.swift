import Foundation

/// Adds a time-to-live to any `KeyedDatastore`.
///
/// The guide's cache-expiry design lives here rather than in a Repository: an
/// expired record is reported as absent, so the Repository's ordinary
/// "miss means ask the Service" path refreshes it with no expiry logic of its
/// own, and callers cannot tell a stale entry from a cold one.
struct KeyedExpiringDatastore: KeyedDatastore {

    init(
        wrapping wrapped: any KeyedDatastore,
        timeToLive: TimeInterval,
        dateProvider: any DateProvider
    ) {
        self.wrapped = wrapped
        self.timeToLive = timeToLive
        self.dateProvider = dateProvider
    }

    func get<Key: Hashable & Sendable, Value: Codable & Sendable>(
        with key: Key
    ) async throws -> Value? {
        let envelope: Expiring<Value>? = try await wrapped.get(with: key)
        guard let envelope else { return nil }

        guard !envelope.isExpired(asOf: await dateProvider.now()) else {
            // Reclaim the space now; a stale record will never be served again.
            try await wrapped.remove(key: key)
            return nil
        }

        return envelope.value
    }

    func save<Key: Hashable & Sendable, Value: Codable & Sendable>(
        _ value: Value,
        for key: Key
    ) async throws {
        let expiresAt = await dateProvider.now().addingTimeInterval(timeToLive)
        try await wrapped.save(Expiring(value: value, expiresAt: expiresAt), for: key)
    }

    func remove<Key: Hashable & Sendable>(key: Key) async throws {
        try await wrapped.remove(key: key)
    }

    func flush() async throws {
        try await wrapped.flush()
    }

    private let wrapped: any KeyedDatastore
    private let timeToLive: TimeInterval
    private let dateProvider: any DateProvider
}
