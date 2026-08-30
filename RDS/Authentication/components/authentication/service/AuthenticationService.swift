import Foundation

/// Exchanges credentials for a session with whoever authenticates users.
protocol AuthenticationService: Sendable {
    func signIn(username: String, password: String) async throws -> Session
    func signOut(token: String) async throws
}
