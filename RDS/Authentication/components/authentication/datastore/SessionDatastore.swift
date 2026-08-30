import Foundation

/// Holds the current session and is the single source of truth for "who is
/// signed in".
protocol SessionDatastore: Sendable {
    func currentSession() async -> Session?
    func save(_ session: Session) async
    func clear() async

    /// The current session, and every change to it.
    ///
    /// Anything that needs to react to sign-in or sign-out observes this. The
    /// previous design put `@Published` on a plain class that did not conform to
    /// `ObservableObject`, so the property compiled, published nothing, and no
    /// view ever updated from it.
    func changes() async -> AsyncStream<Session?>
}
