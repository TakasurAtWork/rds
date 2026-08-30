import Foundation

/// The only error type `LocationRepository` throws.
public enum LocationError: Error {
    case permissionDenied
    case locationUnavailable(inner: NSError?)
    case noLastKnownLocation
    case service(inner: NSError?)
    case generic(message: String? = nil, inner: NSError? = nil)
}
