import Foundation

/// Talks to whatever actually owns events remotely.
///
/// Named in domain terms - create, update, delete - and not in transport terms.
/// No caller can tell whether this is REST, GraphQL, or a local file, which is
/// what lets the transport change without a single call site moving.
protocol EventManagementService: Sendable {
    func createEvent(_ event: Event) async throws -> Event
    func updateEvent(_ event: Event) async throws -> Event
    func deleteEvent(byId id: String) async throws
    func getAllEvents() async throws -> [Event]
}
