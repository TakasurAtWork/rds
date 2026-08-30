import Foundation
import CoreLocation

/// `GeofencingService` over a `CLLocationManager` of its own.
///
/// The manager is not shared with the current-location component. Sharing one
/// meant sharing its single `delegate` slot: whichever component attached second
/// silently took ownership of every callback, so region events were delivered to
/// a delegate that ignored them.
///
/// Methods are `async` even though the platform calls return immediately, so a
/// future implementation that has to await permission or persist state does not
/// change a single call site.
@MainActor
final class CoreLocationGeofencingService: NSObject, GeofencingService {

    override init() {
        self.locationManager = CLLocationManager()
        super.init()
        self.locationManager.delegate = self
    }

    func startMonitoring(_ region: GeofenceRegion) async throws {
        guard CLLocationManager.isMonitoringAvailable(for: CLCircularRegion.self) else {
            throw GeofencingError.monitoringUnavailable
        }

        // The platform silently stops monitoring the oldest region past its
        // limit, which looks like a geofence that just stopped working.
        guard locationManager.monitoredRegions.count < Self.regionLimit else {
            throw GeofencingError.tooManyRegions(limit: Self.regionLimit)
        }

        locationManager.startMonitoring(for: circularRegion(from: region))
    }

    func stopMonitoring(_ region: GeofenceRegion) async throws {
        let match = locationManager.monitoredRegions.first { $0.identifier == region.id }
        guard let match else { return }
        locationManager.stopMonitoring(for: match)
    }

    // MARK: - Private

    private func circularRegion(from region: GeofenceRegion) -> CLCircularRegion {
        CLCircularRegion(
            center: CLLocationCoordinate2D(latitude: region.latitude, longitude: region.longitude),
            radius: region.radiusInMetres,
            identifier: region.id
        )
    }

    private static let regionLimit = 20

    private let locationManager: CLLocationManager
}

extension CoreLocationGeofencingService: CLLocationManagerDelegate {}
