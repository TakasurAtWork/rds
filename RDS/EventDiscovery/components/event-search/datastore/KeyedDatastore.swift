import Foundation

public protocol KeyedDatastore {
    func get<Key: Hashable, Value: Codable>(with key: Key) async throws -> Value?
    func save<Key: Hashable, Value: Codable>(
        _ value: Value,
        for key: Key
    ) async throws
}