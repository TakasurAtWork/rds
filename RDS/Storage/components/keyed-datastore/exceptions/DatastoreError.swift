import Foundation

/// Errors raised by `KeyedDatastore` conformances.
///
/// Every case carries an `inner` error so a failure keeps its chain of causes as
/// it is wrapped and rethrown by the layers above.
public enum DatastoreError: Error {
    case readError(key: String, inner: Error?)
    case writeError(key: String, inner: Error?)
    case deleteError(key: String, inner: Error?)
    case flushError(inner: Error?)

    /// The stored bytes exist but no longer decode into the requested type -
    /// almost always a model change shipped without a cache migration.
    case incompatibleStoredValue(key: String, expected: String, inner: Error?)
}
