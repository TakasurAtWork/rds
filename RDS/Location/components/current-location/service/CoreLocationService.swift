import Foundation
import CoreLocation

/// `LocationService` over `CLLocationManager`.
///
/// Main-actor isolated so its request bookkeeping needs no lock, with the
/// delegate callbacks explicitly `nonisolated` and hopping back on.
///
/// Two bugs are fixed here that a single-slot continuation design cannot avoid:
///
/// 1. Concurrent callers. The previous version stored one continuation in a
///    `var`, so a second `getCurrentLocation()` overwrote the first before it
///    resumed. The overwritten continuation was never resumed - its caller hung
///    forever and `CheckedContinuation` reported a leak. Requests are now held in
///    an array and all of them resume together, with only the first triggering an
///    actual `requestLocation()`.
///
/// 2. Permission. `locationManagerDidChangeAuthorization` fires as soon as a
///    delegate is attached, while the status is still `.notDetermined`. The
///    previous version resumed the waiting caller with `false` at that moment -
///    reporting "denied" before the prompt was even shown - and then resumed a
///    `nil` continuation when the real answer arrived, dropping it. The initial
///    `.notDetermined` callback is now ignored.
@MainActor
final class CoreLocationService: NSObject, LocationService {

    init(locationManager: CLLocationManager) {
        self.locationManager = locationManager
        super.init()
        self.locationManager.delegate = self
    }

    func currentLocation() async throws -> CLLocationCoordinate2D {
        try await withCheckedThrowingContinuation { continuation in
            locationRequests.append(continuation)
            // Coalesce: one platform request serves every caller waiting on it.
            if locationRequests.count == 1 {
                locationManager.requestLocation()
            }
        }
    }

    func requestPermission() async -> CLAuthorizationStatus {
        let status = locationManager.authorizationStatus
        guard status == .notDetermined else {
            return status
        }

        return await withCheckedContinuation { continuation in
            permissionRequests.append(continuation)
            if permissionRequests.count == 1 {
                locationManager.requestWhenInUseAuthorization()
            }
        }
    }

    func authorizationStatus() async -> CLAuthorizationStatus {
        locationManager.authorizationStatus
    }

    // MARK: - Private

    private func resumeLocationRequests(with coordinate: CLLocationCoordinate2D) {
        let waiting = locationRequests
        locationRequests.removeAll()
        for continuation in waiting {
            continuation.resume(returning: coordinate)
        }
    }

    private func failLocationRequests(with error: NSError) {
        let waiting = locationRequests
        locationRequests.removeAll()
        for continuation in waiting {
            continuation.resume(throwing: LocationError.locationUnavailable(inner: error))
        }
    }

    private func resumePermissionRequests(with status: CLAuthorizationStatus) {
        let waiting = permissionRequests
        permissionRequests.removeAll()
        for continuation in waiting {
            continuation.resume(returning: status)
        }
    }

    private let locationManager: CLLocationManager
    private var locationRequests: [CheckedContinuation<CLLocationCoordinate2D, Error>] = []
    private var permissionRequests: [CheckedContinuation<CLAuthorizationStatus, Never>] = []
}

// MARK: - CLLocationManagerDelegate

extension CoreLocationService: CLLocationManagerDelegate {

    nonisolated func locationManager(
        _ manager: CLLocationManager,
        didUpdateLocations locations: [CLLocation]
    ) {
        guard let coordinate = locations.last?.coordinate else { return }
        Task { @MainActor in
            resumeLocationRequests(with: coordinate)
        }
    }

    nonisolated func locationManager(
        _ manager: CLLocationManager,
        didFailWithError error: Error
    ) {
        let nsError = error as NSError
        Task { @MainActor in
            failLocationRequests(with: nsError)
        }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor in
            // Attaching a delegate triggers this immediately. Resuming on
            // `.notDetermined` would answer before the user has been asked.
            guard status != .notDetermined else { return }
            resumePermissionRequests(with: status)
        }
    }
}
