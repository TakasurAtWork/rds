import Foundation

protocol GeofencingService: Sendable {
    func startMonitoring(_ region: GeofenceRegion) async throws
    func stopMonitoring(_ region: GeofenceRegion) async throws
}
