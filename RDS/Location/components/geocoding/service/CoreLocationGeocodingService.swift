import Foundation
import CoreLocation

/// `GeocodingService` over `CLGeocoder`.
///
/// An actor because `CLGeocoder` is neither `Sendable` nor safe to drive from
/// several tasks at once - it cancels an in-flight request when a new one starts.
/// Isolating it serialises requests instead of losing them.
actor CoreLocationGeocodingService: GeocodingService {

    init() {}

    func describe(_ coordinate: CLLocationCoordinate2D) async throws -> String {
        let location = CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)

        let placemarks: [CLPlacemark]
        do {
            placemarks = try await geocoder.reverseGeocodeLocation(location)
        } catch let error as CancellationError {
            throw error
        } catch {
            throw GeocodingError.service(inner: error as NSError)
        }

        guard let placemark = placemarks.first else {
            throw GeocodingError.noResults
        }

        let components = [placemark.name, placemark.locality, placemark.administrativeArea]
            .compactMap { $0 }

        guard !components.isEmpty else {
            throw GeocodingError.noResults
        }

        return components.joined(separator: ", ")
    }

    private let geocoder = CLGeocoder()
}
