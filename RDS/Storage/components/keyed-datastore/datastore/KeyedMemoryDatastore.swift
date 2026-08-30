import Foundation

/// Fast, volatile `KeyedDatastore`. Suitable as an L1 cache, or as the whole
/// store for data that must not outlive the process.
actor KeyedMemoryDatastore: KeyedDatastore {

    init() {}

    func get<Key: Hashable & Sendable, Value: Codable & Sendable>(
        with key: Key
    ) async throws -> Value? {
        guard let stored = map[key] else { return nil }

        guard let typed = stored as? Value else {
            // A hit of the wrong type is a programming error - two components
            // sharing a key for different payloads - not a cache miss. Reporting
            // it as `nil` would silently trigger an endless re-fetch loop.
            throw DatastoreError.incompatibleStoredValue(
                key: String(describing: key),
                expected: String(describing: Value.self),
                inner: nil
            )
        }
        return typed
    }

    func save<Key: Hashable & Sendable, Value: Codable & Sendable>(
        _ value: Value,
        for key: Key
    ) async throws {
        map[key] = value
    }

    func remove<Key: Hashable & Sendable>(key: Key) async throws {
        map[key] = nil
    }

    func flush() async throws {
        map.removeAll()
    }

    private var map: [AnyHashable: any Sendable] = [:]
}
