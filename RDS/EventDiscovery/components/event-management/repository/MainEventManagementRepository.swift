import Foundation

/// Main implementation of EventManagementRepository
/// Coordinates between the service layer and datastore for event management operations
class MainEventManagementRepository: EventManagementRepository {
    init(
        datastore: EventManagementDatastore,
        service: EventManagementService
    ) {
        self.datastore = datastore
        self.service = service
    }
    
    func createEvent(_ event: Event) async throws -> Event {
        // Create event via service
        let createdEvent = try await service.createEvent(event)
        
        // Persist the newly created event
        try await datastore.save(createdEvent)
        
        return createdEvent
    }
    
    func updateEvent(_ event: Event) async throws -> Event {
        // Update event via service
        let updatedEvent = try await service.updateEvent(event)
        
        // Persist the updated event
        try await datastore.save(updatedEvent)
        
        return updatedEvent
    }
    
    func deleteEvent(byId id: String) async throws {
        // Delete via service
        try await service.deleteEvent(byId: id)
        
        // Remove from datastore
        try await datastore.delete(byId: id)
    }
    
    func getAllEvents() async throws -> [Event] {
        // First try to get from datastore (cached)
        let cachedEvents = try await datastore.getAll()
        if !cachedEvents.isEmpty {
            return cachedEvents
        }
        
        // If no cached events, fetch from service
        let events = try await service.getAllEvents()
        
        // Cache the events
        for event in events {
            try await datastore.save(event)
        }
        
        return events
    }
    
    private let datastore: EventManagementDatastore
    private let service: EventManagementService
}