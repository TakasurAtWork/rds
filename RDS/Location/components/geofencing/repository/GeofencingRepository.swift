import Foundation

public protocol GeofencingRepository: Sendable {
    func startMonitoring(_ region: GeofenceRegion) async throws
    func stopMonitoring(_ region: GeofenceRegion) async throws
    func monitoredRegions() async throws -> [GeofenceRegion]

    /// Re-establishes monitoring for everything previously requested.
    ///
    /// Monitoring does not survive a relaunch, so without this call the app
    /// quietly stops honouring geofences the user believes are still active.
    func restoreMonitoring() async throws
}
