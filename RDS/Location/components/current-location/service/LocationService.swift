import Foundation
import CoreLocation

/// Bridges the platform's location facility.
protocol LocationService: Sendable {
    func currentLocation() async throws -> CLLocationCoordinate2D
    func requestPermission() async -> CLAuthorizationStatus
    func authorizationStatus() async -> CLAuthorizationStatus
}
