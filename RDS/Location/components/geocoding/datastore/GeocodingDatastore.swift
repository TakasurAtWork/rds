import Foundation
import CoreLocation

/// Caches descriptions of coordinates.
protocol GeocodingDatastore: Sendable {
    func description(for coordinate: CLLocationCoordinate2D) async throws -> String?
    func save(_ description: String, for coordinate: CLLocationCoordinate2D) async throws
}
