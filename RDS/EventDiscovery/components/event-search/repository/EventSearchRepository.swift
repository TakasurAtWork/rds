import Foundation
import CoreLocation

public protocol EventSearchRepository: Sendable {
    func getEvent(byId id: String) async throws -> Event
    func findEvents(near location: CLLocationCoordinate2D) async throws -> [Event]

    /// Discards cached search data. Exists so the application can invalidate on
    /// sign-out or account switch without knowing a cache is involved.
    func clearCache() async throws
}
