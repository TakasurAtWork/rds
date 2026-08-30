import Foundation

public enum GeofencingError: Error {
    case monitoringUnavailable
    case tooManyRegions(limit: Int)
    case service(inner: NSError?)
}
