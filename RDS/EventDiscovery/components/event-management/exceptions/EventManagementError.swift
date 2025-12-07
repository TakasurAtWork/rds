import Foundation

/// Errors that can occur during event management operations
public enum EventManagementError: Error {
    case eventNotFound
    case invalidEventData
    case saveFailed(Error)
    case deleteFailed(Error)
}