import Foundation

/// Builds the Authentication framework's components and owns its session state.
///
/// The framework previously exposed `makeAuthenticationService()` publicly and
/// had no Repository and no Datastore at all, so consumers talked straight to a
/// Service and each screen kept its own idea of whether anyone was signed in.
/// Only the Repository is public now.
public final class AuthenticationDependencyContainer: Sendable {

    public init(
        keychainService: String,
        logProvider: any LoggingProvider,
        dateProvider: any DateProvider
    ) {
        self.logProvider = logProvider
        self.dateProvider = dateProvider
        self.sessionDatastore = MainSessionDatastore()
        self.credentialDatastore = KeychainCredentialDatastore(service: keychainService)
    }

    // MARK: - Public Factory Methods

    public func makeAuthenticationRepository() -> any AuthenticationRepository {
        MainAuthenticationRepository(
            sessionDatastore: sessionDatastore,
            credentialDatastore: credentialDatastore,
            service: makeAuthenticationService(),
            logProvider: logProvider
        )
    }

    /// How other frameworks learn who the user is.
    ///
    /// Handed out as the Provider protocol, never as `MainSessionDatastore`, so
    /// nothing outside this framework depends on how session state is held.
    public func makeCurrentUserProvider() -> any CurrentUserProvider {
        sessionDatastore
    }

    // MARK: - Private Factory Methods

    private func makeAuthenticationService() -> any AuthenticationService {
        StaticAuthenticationService(dateProvider: dateProvider)
    }

    // MARK: - Private Properties

    /// Held as the concrete type because it is published under two protocols -
    /// `SessionDatastore` to this framework's Repository, `CurrentUserProvider`
    /// to everyone else. A Dependency Container is the one place allowed to know
    /// a concrete type; nothing it hands out does.
    private let sessionDatastore: MainSessionDatastore
    private let credentialDatastore: any CredentialDatastore
    private let logProvider: any LoggingProvider
    private let dateProvider: any DateProvider
}
