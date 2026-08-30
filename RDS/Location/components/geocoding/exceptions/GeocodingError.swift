import Foundation

public enum GeocodingError: Error {
    case noResults
    case service(inner: NSError?)
    case datastore(inner: Error?)
}
