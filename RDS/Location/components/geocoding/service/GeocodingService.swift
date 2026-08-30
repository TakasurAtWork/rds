import Foundation
import CoreLocation

/// Turns coordinates into something readable.
protocol GeocodingService: Sendable {
    func describe(_ coordinate: CLLocationCoordinate2D) async throws -> String
}
