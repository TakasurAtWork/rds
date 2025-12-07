import Foundation

public protocol EventSearchAPIKeyProvider {
    func getEventSearchAPIKey() async -> String
}