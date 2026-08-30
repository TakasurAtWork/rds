import Foundation
import CoreLocation

/// Retains the most recent known location.
protocol LocationDatastore: Sendable {
    func lastKnownLocation() async -> CLLocationCoordinate2D?
    func save(_ coordinate: CLLocationCoordinate2D) async
    func clear() async
}
