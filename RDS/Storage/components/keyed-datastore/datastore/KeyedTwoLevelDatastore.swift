import Foundation

/// Composes a fast/expensive store over a slow/cheap one.
///
/// Reads try L1, fall back to L2 and promote the hit into L1. Writes go to both.
/// Neither level knows the other exists, which is the point: the composition is
/// what changes storage strategy, not the Repository above it.
struct KeyedTwoLevelDatastore: KeyedDatastore {

    init(levelOne: any KeyedDatastore, levelTwo: any KeyedDatastore) {
        self.levelOne = levelOne
        self.levelTwo = levelTwo
    }

    func get<Key: Hashable & Sendable, Value: Codable & Sendable>(
        with key: Key
    ) async throws -> Value? {
        if let hit: Value = try await levelOne.get(with: key) {
            return hit
        }

        guard let hit: Value = try await levelTwo.get(with: key) else {
            return nil
        }

        try await levelOne.save(hit, for: key)
        return hit
    }

    func save<Key: Hashable & Sendable, Value: Codable & Sendable>(
        _ value: Value,
        for key: Key
    ) async throws {
        try await levelOne.save(value, for: key)
        try await levelTwo.save(value, for: key)
    }

    func remove<Key: Hashable & Sendable>(key: Key) async throws {
        // Both levels are cleared even if the first throws, otherwise a failure
        // in L1 leaves a resurrectable copy in L2 that the next read promotes
        // straight back into L1.
        do {
            try await levelOne.remove(key: key)
        } catch {
            try await levelTwo.remove(key: key)
            throw error
        }
        try await levelTwo.remove(key: key)
    }

    func flush() async throws {
        do {
            try await levelOne.flush()
        } catch {
            try await levelTwo.flush()
            throw error
        }
        try await levelTwo.flush()
    }

    private let levelOne: any KeyedDatastore
    private let levelTwo: any KeyedDatastore
}
