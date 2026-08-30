import Foundation

/// The only error type `EventSearchRepository` throws.
///
/// Each case carries the error that caused it, so a caller that cares can walk
/// the chain to the original `DatastoreError` or transport failure, while a
/// caller that does not can switch on four cases instead of every error type
/// every layer beneath might produce.
public enum EventSearchError: Error {
    case notFound(id: String)
    case missingAPIKey
    case service(inner: Error?)
    case datastore(inner: Error?)
    case generic(message: String? = nil, inner: Error? = nil)
}
