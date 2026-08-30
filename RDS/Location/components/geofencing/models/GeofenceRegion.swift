import Foundation
import CoreLocation

/// A monitored region, in the framework's own terms.
///
/// Deliberately not `CLCircularRegion`: a Service must not leak the type of the
/// facility behind it, and the platform type is a non-`Sendable` class that
/// cannot cross an isolation boundary. Owning the model makes the API both
/// portable and concurrency-safe.
public struct GeofenceRegion: Codable, Sendable, Hashable, Identifiable {
    public let id: String
    public let latitude: Double
    public let longitude: Double
    public let radiusInMetres: Double

    public init(id: String, latitude: Double, longitude: Double, radiusInMetres: Double) {
        self.id = id
        self.latitude = latitude
        self.longitude = longitude
        self.radiusInMetres = radiusInMetres
    }
}
