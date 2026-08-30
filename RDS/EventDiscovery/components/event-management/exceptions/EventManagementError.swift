import Foundation

/// The only error type `EventManagementRepository` throws.
public enum EventManagementError: Error {
    case eventNotFound(id: String)
    case invalidEventData(reason: String)
    case service(inner: Error?)
    case datastore(inner: Error?)
    case generic(message: String? = nil, inner: Error? = nil)
}
