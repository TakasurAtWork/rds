import Foundation

/// A signed-in session.
///
/// Carries a token rather than the password: nothing beyond the sign-in call
/// itself has any reason to hold a user's password, and a token can be revoked.
public struct Session: Codable, Sendable, Equatable {
    public let username: String
    public let token: String
    public let signedInAt: Date

    public init(username: String, token: String, signedInAt: Date) {
        self.username = username
        self.token = token
        self.signedInAt = signedInAt
    }
}
