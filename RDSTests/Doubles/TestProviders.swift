import Foundation
@testable import RDS

/// A clock the test controls, so expiry can be exercised without sleeping.
actor MutableDateProvider: DateProvider {
    init(now: Date) {
        self.current = now
    }

    func now() async -> Date {
        current
    }

    func advance(by interval: TimeInterval) {
        current = current.addingTimeInterval(interval)
    }

    private var current: Date
}

/// Swallows log output, and records it so a test can assert that a failure was
/// reported rather than silently dropped.
actor RecordingLoggingProvider: LoggingProvider {
    func info(_ message: String) async {
        messages.append(message)
    }

    func warning(_ message: String) async {
        messages.append(message)
        warnings.append(message)
    }

    func error(_ message: String, inner: Error?) async {
        messages.append(message)
        errors.append(message)
    }

    func recordedWarnings() -> [String] {
        warnings
    }

    func recordedErrors() -> [String] {
        errors
    }

    private var messages: [String] = []
    private var warnings: [String] = []
    private var errors: [String] = []
}

struct StubEventSearchAPIKeyProvider: EventSearchAPIKeyProvider {
    init(key: String) {
        self.key = key
    }

    func getEventSearchAPIKey() async -> String {
        key
    }

    private let key: String
}
