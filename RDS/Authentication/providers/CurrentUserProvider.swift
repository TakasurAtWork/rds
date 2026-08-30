import Foundation

/// Declares a source of "who is signed in", for components that need it but have
/// no business depending on the Authentication framework.
public protocol CurrentUserProvider: Sendable {
    func getCurrentUsername() async -> String?
}
