import Foundation

/// Drives the settings screen.
///
/// Session state is observed rather than sampled. The previous version read
/// `isAuthenticated()` once in `init` and then only changed it after its own
/// sign-in call, so a session that ended anywhere else left this screen claiming
/// the user was still signed in.
@Observable
@MainActor
public final class SettingsViewModel {

    public init(authenticationRepository: any AuthenticationRepository) {
        self.authenticationRepository = authenticationRepository
    }

    public private(set) var session: Session?
    public private(set) var isBusy = false
    public private(set) var errorMessage: String?

    public var isSignedIn: Bool { session != nil }

    func start() async {
        let changes = await authenticationRepository.observeSession()

        // Restore before following, so a returning user is not shown as signed
        // out for the first frame.
        do {
            _ = try await authenticationRepository.restoreSession()
        } catch is CancellationError {
            return
        } catch {
            errorMessage = Self.message(for: error)
        }

        for await session in changes {
            self.session = session
        }
    }

    func signIn(username: String, password: String) async {
        isBusy = true
        errorMessage = nil

        do {
            _ = try await authenticationRepository.signIn(username: username, password: password)
        } catch is CancellationError {
            isBusy = false
            return
        } catch {
            errorMessage = Self.message(for: error)
        }

        isBusy = false
    }

    func signOut() async {
        isBusy = true
        errorMessage = nil

        do {
            try await authenticationRepository.signOut()
        } catch is CancellationError {
            isBusy = false
            return
        } catch {
            errorMessage = Self.message(for: error)
        }

        isBusy = false
    }

    static func message(for error: Error) -> String {
        guard let error = error as? AuthenticationError else {
            return "Something went wrong. Please try again."
        }

        switch error {
        case .invalidCredentials:
            return "That username and password didn't match."
        case .notSignedIn:
            return "You're already signed out."
        case .service:
            return "We couldn't reach the sign-in service. Please try again."
        case .datastore:
            return "We couldn't save your sign-in on this device."
        case .generic(let message, _):
            return message ?? "Something went wrong. Please try again."
        }
    }

    private let authenticationRepository: any AuthenticationRepository
}
