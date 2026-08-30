import Foundation
import CoreLocation

/// Declares a source of "where the user is".
///
/// This is the guide's worked example of a Provider replacing a parameter: a
/// component that needs coordinates asks for this instead of taking a location
/// argument on every call, so its callers need one dependency rather than two and
/// handle one failure instead of two.
public protocol CurrentLocationProvider: Sendable {
    func getCurrentLocation() async throws -> CLLocationCoordinate2D
}
