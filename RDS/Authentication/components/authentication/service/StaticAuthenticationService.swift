import Foundation

/// Stand-in `AuthenticationService` for development.
///
/// Stateless, and it can fail. An earlier version returned `true`
/// unconditionally, which meant no caller's error path was ever exercised and
/// every screen built against it was written as though sign-in cannot fail.
struct StaticAuthenticationService: AuthenticationService {

    init(dateProvider: any DateProvider) {
        self.dateProvider = dateProvider
    }

    func signIn(username: String, password: String) async throws -> Session {
        guard !username.isEmpty, !password.isEmpty else {
            throw AuthenticationError.invalidCredentials
        }

        return Session(
            username: username,
            token: "static-token-for-\(username)",
            signedInAt: await dateProvider.now()
        )
    }

    func signOut(token: String) async throws {}

    private let dateProvider: any DateProvider
}
