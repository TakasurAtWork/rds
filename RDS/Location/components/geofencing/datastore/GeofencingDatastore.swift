import Foundation

/// Remembers which regions the app asked to monitor.
///
/// The platform's own list is not a substitute: it is lost between launches, so
/// without this there is no way to re-establish monitoring on start-up.
protocol GeofencingDatastore: Sendable {
    func monitoredRegions() async throws -> [GeofenceRegion]
    func save(_ region: GeofenceRegion) async throws
    func remove(_ region: GeofenceRegion) async throws
}
