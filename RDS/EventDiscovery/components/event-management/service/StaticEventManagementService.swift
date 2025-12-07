import Foundation

/// Static implementation of EventManagementService for local event management
/// This service manages events in memory and simulates API operations
class StaticEventManagementService: EventManagementService {
    private var events: [Event] = []
    
    func createEvent(_ event: Event) async throws -> Event {
        events.append(event)
        return event
    }
    
    func updateEvent(_ event: Event) async throws -> Event {
        if let index = events.firstIndex(where: { $0.id == event.id }) {
            events[index] = event
            return event
        }
        throw EventManagementError.eventNotFound
    }
    
    func deleteEvent(byId id: String) async throws {
        if let index = events.firstIndex(where: { $0.id == id }) {
            events.remove(at: index)
        } else {
            throw EventManagementError.eventNotFound
        }
    }
    
    func getAllEvents() async throws -> [Event] {
        return events
    }
}