import Foundation

/// Durable, secure storage for the signed-in session.
///
/// Asynchronous even though today's implementation is a synchronous Keychain
/// call, because the guide's whole reason for the async mandate applies here: if
/// this ever moves behind a network or a biometric prompt, no caller changes.
protocol CredentialDatastore: Sendable {
    func save(_ session: Session) async throws
    func storedSession() async throws -> Session?
    func clear() async throws
}
