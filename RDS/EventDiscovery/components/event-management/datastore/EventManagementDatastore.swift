import Foundation

/// Datastore protocol for persisting event management data
protocol EventManagementDatastore {
    /// Retrieves an event by its ID
    /// - Parameter id: The event ID
    /// - Returns: The event if found, nil otherwise
    func get(byId id: String) async throws -> Event?
    
    /// Saves an event to the datastore
    /// - Parameter event: The event to save
    func save(_ event: Event) async throws
    
    /// Deletes an event by its ID
    /// - Parameter id: The event ID to delete
    func delete(byId id: String) async throws
    
    /// Retrieves all events from the datastore
    /// - Returns: Array of all events
    func getAll() async throws -> [Event]
}