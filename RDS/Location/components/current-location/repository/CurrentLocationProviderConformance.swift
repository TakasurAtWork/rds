import Foundation
import CoreLocation

/// The Repository is what other frameworks receive as a `CurrentLocationProvider`.
///
/// Publishing the Repository rather than the Datastore means consumers get the
/// permission check and the fallback logic too, instead of a raw cached value
/// that may never have been populated.
extension MainLocationRepository: CurrentLocationProvider {
    func getCurrentLocation() async throws -> CLLocationCoordinate2D {
        try await currentLocation()
    }
}
