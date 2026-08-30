import Foundation

/// Supplies "now".
///
/// Injected rather than read from `Date()` directly so expiry behaviour is
/// testable: a test hands over a clock it controls instead of sleeping.
public protocol DateProvider: Sendable {
    func now() async -> Date
}

/// Reads the device clock.
public struct SystemDateProvider: DateProvider {
    public init() {}

    public func now() async -> Date {
        Date()
    }
}
