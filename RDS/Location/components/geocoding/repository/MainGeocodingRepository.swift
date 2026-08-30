import Foundation
import CoreLocation

/// Coordinates the geocoding cache and the platform geocoder.
///
/// Reverse geocoding is rate-limited by the system, so the cache is not a
/// nicety - without it a screen that renders a list of coordinates will start
/// getting failures.
struct MainGeocodingRepository: GeocodingRepository {

    init(
        datastore: any GeocodingDatastore,
        service: any GeocodingService,
        logProvider: any LoggingProvider
    ) {
        self.datastore = datastore
        self.service = service
        self.logProvider = logProvider
    }

    func describe(_ coordinate: CLLocationCoordinate2D) async throws -> String {
        if let cached = await cachedDescription(for: coordinate) {
            return cached
        }

        let description: String
        do {
            description = try await service.describe(coordinate)
        } catch let error as CancellationError {
            throw error
        } catch let error as GeocodingError {
            throw error
        } catch {
            throw GeocodingError.service(inner: error as NSError)
        }

        do {
            try await datastore.save(description, for: coordinate)
        } catch {
            await logProvider.warning(
                "geocoding: could not cache description - \(String(describing: error))"
            )
        }

        return description
    }

    private func cachedDescription(for coordinate: CLLocationCoordinate2D) async -> String? {
        do {
            return try await datastore.description(for: coordinate)
        } catch {
            await logProvider.warning(
                "geocoding: cache read failed - \(String(describing: error))"
            )
            return nil
        }
    }

    private let datastore: any GeocodingDatastore
    private let service: any GeocodingService
    private let logProvider: any LoggingProvider
}
