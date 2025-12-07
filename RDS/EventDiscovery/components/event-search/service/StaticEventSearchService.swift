import Foundation
import CoreLocation

class StaticEventSearchService: EventSearchService {
    
    private var events: [Event] = [
        Event(id: "evt123", name: "Tech Conference 2024", location: "San Francisco", date: Date(), latitude: 37.7749, longitude: -122.4194),
        Event(id: "evt456", name: "Art Gallery Opening", location: "Oakland", date: Date().addingTimeInterval(86400), latitude: 37.8044, longitude: -122.2712),
        Event(id: "evt789", name: "Community Food Festival", location: "Berkeley", date: Date().addingTimeInterval(172800), latitude: 37.8715, longitude: -122.2730)
    ]
    
    func getEvent(byId id: String) async throws -> Event {
        if let event = events.first(where: { $0.id == id }) {
            return event
        }
        return Event(id: "evt123", name: "Tech Conference 2024", location: "San Francisco", date: Date(), latitude: 37.7749, longitude: -122.4194)
    }
    
    func findEvents(near location: CLLocationCoordinate2D) async throws -> [Event] {
        events
    }
    
}