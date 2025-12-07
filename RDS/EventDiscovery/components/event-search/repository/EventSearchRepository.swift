import Foundation
import CoreLocation

public protocol EventSearchRepository {
    func getEvent(byId id: String) async throws -> Event
    func findEvents(near location: CLLocationCoordinate2D) async throws -> [Event]
}