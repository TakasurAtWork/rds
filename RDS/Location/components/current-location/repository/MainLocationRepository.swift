import Foundation
import CoreLocation

/// Coordinates the location Service and the last-known-location Datastore.
///
/// This is the variant the guide names but does not design: the Service holds the
/// truth and the Datastore is the fallback, rather than the other way round. The
/// hazard it warns about is real, so a served fallback is always reported - a
/// long-running location failure must not look like success forever.
struct MainLocationRepository: LocationRepository {

    init(
        datastore: any LocationDatastore,
        service: any LocationService,
        logProvider: any LoggingProvider
    ) {
        self.datastore = datastore
        self.service = service
        self.logProvider = logProvider
    }

    func requestPermission() async -> Bool {
        let status = await service.requestPermission()
        return status == .authorizedWhenInUse || status == .authorizedAlways
    }

    func currentLocation() async throws -> CLLocationCoordinate2D {
        let status = await service.authorizationStatus()
        guard status != .denied, status != .restricted else {
            throw LocationError.permissionDenied
        }

        do {
            let coordinate = try await service.currentLocation()
            await datastore.save(coordinate)
            return coordinate
        } catch let error as CancellationError {
            throw error
        } catch {
            guard let fallback = await datastore.lastKnownLocation() else {
                if let locationError = error as? LocationError {
                    throw locationError
                }
                throw LocationError.locationUnavailable(inner: error as NSError)
            }

            await logProvider.warning(
                "current-location: serving last known location after a failure - \(String(describing: error))"
            )
            return fallback
        }
    }

    func lastKnownLocation() async -> CLLocationCoordinate2D? {
        await datastore.lastKnownLocation()
    }

    private let datastore: any LocationDatastore
    private let service: any LocationService
    private let logProvider: any LoggingProvider
}
