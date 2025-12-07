import Foundation

/// Errors that can occur during datastore operations
public enum DatastoreError: Error {
    case readError(key: String, error: Error)
    case writeError(key: String, error: Error)
    case deleteError(key: String, error: Error)
    case flushError(error: Error)
}