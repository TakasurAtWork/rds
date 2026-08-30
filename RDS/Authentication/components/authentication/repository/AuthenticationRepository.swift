import Foundation

/// Sign in, sign out, and observe who is signed in.
public protocol AuthenticationRepository: Sendable {
    /// Rebuilds a session from durable storage, if there is one.
    func restoreSession() async throws -> Session?

    func signIn(username: String, password: String) async throws -> Session
    func signOut() async throws

    func currentSession() async -> Session?

    /// The current session and every change to it.
    func observeSession() async -> AsyncStream<Session?>
}
