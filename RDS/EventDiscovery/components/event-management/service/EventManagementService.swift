import Foundation

/// Service protocol for event management operations
protocol EventManagementService {
    /// Creates a new event
    /// - Parameter event: The event to create
    /// - Returns: The created event with any server-assigned properties
    func createEvent(_ event: Event) async throws -> Event
    
    /// Updates an existing event
    /// - Parameter event: The event to update
    /// - Returns: The updated event
    func updateEvent(_ event: Event) async throws -> Event
    
    /// Deletes an event by ID
    /// - Parameter id: The ID of the event to delete
    func deleteEvent(byId id: String) async throws
    
    /// Gets all events managed by the user
    /// - Returns: Array of all events
    func getAllEvents() async throws -> [Event]
}