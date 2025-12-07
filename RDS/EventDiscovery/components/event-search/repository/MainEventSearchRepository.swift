import Foundation
import CoreLocation

class MainEventSearchRepository: EventSearchRepository {
    init(
        datastore: EventSearchDatastore,
        service: EventSearchService
    ) {
        self.datastore = datastore
        self.service = service
    }
    
    func getEvent(byId id: String) async throws -> Event {
        // Check cache first
        if let event = try await datastore.get(byId: id) {
            return event
        }
        
        // Fetch from service if not in cache
        let event = try await service.getEvent(byId: id)
        
        // Save to cache for future requests
        try await datastore.save(event)
        
        return event
    }
    
    func findEvents(near location: CLLocationCoordinate2D) async throws -> [Event] {
        // Pass through to service (no caching for search results per business rules)
        try await service.findEvents(near: location)
    }
    
    private let datastore: EventSearchDatastore
    private let service: EventSearchService
}