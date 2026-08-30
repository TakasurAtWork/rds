import Foundation
import CoreLocation

/// Types the generic `KeyedDatastore` to coordinate descriptions.
struct MainGeocodingDatastore: GeocodingDatastore {

    init(coreDatastore: any KeyedDatastore) {
        self.coreDatastore = coreDatastore
    }

    func description(for coordinate: CLLocationCoordinate2D) async throws -> String? {
        try await coreDatastore.get(with: Self.key(for: coordinate))
    }

    func save(_ description: String, for coordinate: CLLocationCoordinate2D) async throws {
        try await coreDatastore.save(description, for: Self.key(for: coordinate))
    }

    /// Rounds to roughly a hundred metres before keying.
    ///
    /// Keying on raw coordinates would produce a fresh key for every GPS jitter
    /// of a metre, so the cache would never be hit and would grow without bound.
    private static func key(for coordinate: CLLocationCoordinate2D) -> String {
        let latitude = (coordinate.latitude * 1000).rounded() / 1000
        let longitude = (coordinate.longitude * 1000).rounded() / 1000
        return "\(latitude),\(longitude)"
    }

    private let coreDatastore: any KeyedDatastore
}
