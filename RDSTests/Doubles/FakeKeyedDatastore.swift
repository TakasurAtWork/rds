import Foundation
@testable import RDS

/// In-memory `KeyedDatastore` for tests.
///
/// `get` and `save` yield before touching storage on purpose. Without a real
/// suspension point, concurrent callers never interleave and a test cannot catch
/// a lost update caused by a read-modify-write straddling an `await`.
actor FakeKeyedDatastore: KeyedDatastore {

    init() {}

    func get<Key: Hashable & Sendable, Value: Codable & Sendable>(
        with key: Key
    ) async throws -> Value? {
        await Task.yield()
        readCount += 1

        if let readError {
            throw readError
        }
        return storage[key] as? Value
    }

    func save<Key: Hashable & Sendable, Value: Codable & Sendable>(
        _ value: Value,
        for key: Key
    ) async throws {
        await Task.yield()
        writeCount += 1

        if let writeError {
            throw writeError
        }
        storage[key] = value
    }

    func remove<Key: Hashable & Sendable>(key: Key) async throws {
        await Task.yield()
        storage[key] = nil
    }

    func flush() async throws {
        await Task.yield()
        storage.removeAll()
    }

    // MARK: - Test control

    func failReads(with error: Error) {
        readError = error
    }

    func failWrites(with error: Error) {
        writeError = error
    }

    func reads() -> Int { readCount }
    func writes() -> Int { writeCount }

    private var storage: [AnyHashable: any Sendable] = [:]
    private var readError: Error?
    private var writeError: Error?
    private var readCount = 0
    private var writeCount = 0
}
