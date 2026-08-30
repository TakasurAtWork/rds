import Foundation

/// The only error type `AuthenticationRepository` throws.
public enum AuthenticationError: Error {
    case invalidCredentials
    case notSignedIn
    case service(inner: Error?)
    case datastore(inner: Error?)
    case generic(message: String? = nil, inner: Error? = nil)
}
