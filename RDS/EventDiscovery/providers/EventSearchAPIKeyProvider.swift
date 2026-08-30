import Foundation

/// Declares that the Event Discovery framework needs an API key, without any
/// opinion on where it comes from. The application conforms something to this
/// and hands it to `EventDiscoveryDependencyContainer` at construction.
public protocol EventSearchAPIKeyProvider: Sendable {
    func getEventSearchAPIKey() async -> String
}
