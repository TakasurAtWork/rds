import Foundation

public protocol EventSearchDatastore {
    func get(byId id: String) async throws -> Event?
    func save(_ event: Event) async throws
}