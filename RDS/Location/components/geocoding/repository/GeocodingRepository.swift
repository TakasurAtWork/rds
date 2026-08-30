import Foundation
import CoreLocation

public protocol GeocodingRepository: Sendable {
    func describe(_ coordinate: CLLocationCoordinate2D) async throws -> String
}
