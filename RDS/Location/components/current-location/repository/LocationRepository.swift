import Foundation
import CoreLocation

public protocol LocationRepository: Sendable {
    func requestPermission() async -> Bool
    func currentLocation() async throws -> CLLocationCoordinate2D
    func lastKnownLocation() async -> CLLocationCoordinate2D?
}
