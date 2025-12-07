import Foundation

actor KeyedMemoryDatastore: KeyedDatastore {
    func get<Key: Hashable, Value: Codable>(with key: Key) async throws -> Value? {
        map[key] as? Value
    }
    
    func save<Key: Hashable, Value: Codable>(_ value: Value, for key: Key) async throws {
        map[key] = value
    }
    
    private var map: [AnyHashable: Any] = [:]
}