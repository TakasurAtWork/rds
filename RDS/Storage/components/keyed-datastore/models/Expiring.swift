import Foundation

/// A value with an optional expiry stamp.
///
/// The RDS guide specifies that a Datastore reports an expired record as absent,
/// so a stale entry produces the same `nil` a cold cache would and the Repository
/// re-fetches without any expiry logic of its own. This envelope is what makes
/// that possible for an arbitrary `Value`.
public struct Expiring<Value: Codable & Sendable>: Codable, Sendable {
    public let value: Value

    /// `nil` means "never expires".
    public let expiresAt: Date?

    public init(value: Value, expiresAt: Date?) {
        self.value = value
        self.expiresAt = expiresAt
    }

    public func isExpired(asOf now: Date) -> Bool {
        guard let expiresAt else { return false }
        return now >= expiresAt
    }
}
