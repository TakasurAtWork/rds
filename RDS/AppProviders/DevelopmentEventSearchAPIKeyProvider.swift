import Foundation

/// The application's answer to the Event Discovery framework's declared need for
/// an API key.
///
/// Note where this lives: in the app, not in the framework. The framework states
/// what it needs and stays ignorant of where the value comes from, so swapping
/// this for one that reads a provisioned secret touches one line of
/// `RDSApp` and nothing else.
struct DevelopmentEventSearchAPIKeyProvider: EventSearchAPIKeyProvider {
    func getEventSearchAPIKey() async -> String {
        "development-placeholder-key"
    }
}
