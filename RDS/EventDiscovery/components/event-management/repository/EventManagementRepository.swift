import Foundation

/// Create, update, delete and read the user's events.
public protocol EventManagementRepository: Sendable {
    func createEvent(_ event: Event) async throws -> Event
    func updateEvent(_ event: Event) async throws -> Event
    func deleteEvent(byId id: String) async throws
    func getAllEvents() async throws -> [Event]

    /// The current events, and every subsequent change to them.
    ///
    /// Consumers that need to stay in step - two screens showing the same list -
    /// observe this instead of each fetching and holding a private copy.
    func observeEvents() async -> AsyncStream<[Event]>
}
