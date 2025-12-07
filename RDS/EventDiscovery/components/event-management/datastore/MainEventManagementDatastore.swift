import Foundation

/// Main implementation of EventManagementDatastore
/// Wraps a KeyedDatastore for persistent event storage
actor MainEventManagementDatastore {
    init(coreDatastore: KeyedDatastore) {
        self.coreDatastore = coreDatastore
    }
    
    private let coreDatastore: KeyedDatastore
    private let allEventsKey = "all_events"
}

extension MainEventManagementDatastore: EventManagementDatastore {
    func get(byId id: String) async throws -> Event? {
        try await coreDatastore.get(with: id)
    }
    
    func save(_ event: Event) async throws {
        // Save individual event
        try await coreDatastore.save(event, for: event.id)
        
        // Update the list of all events
        var allEvents: [Event] = (try? await coreDatastore.get(with: allEventsKey)) ?? []
        if let index = allEvents.firstIndex(where: { $0.id == event.id }) {
            allEvents[index] = event
        } else {
            allEvents.append(event)
        }
        try await coreDatastore.save(allEvents, for: allEventsKey)
    }
    
    func delete(byId id: String) async throws {
        // Note: KeyedDatastore doesn't have a delete method, so we'll just remove from the all events list
        var allEvents: [Event] = (try? await coreDatastore.get(with: allEventsKey)) ?? []
        allEvents.removeAll(where: { $0.id == id })
        try await coreDatastore.save(allEvents, for: allEventsKey)
    }
    
    func getAll() async throws -> [Event] {
        (try? await coreDatastore.get(with: allEventsKey)) ?? []
    }
}