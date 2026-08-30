import Foundation
@testable import RDS

actor FakeAuthenticationService: AuthenticationService {

    init(session: Session) {
        self.session = session
    }

    func signIn(username: String, password: String) async throws -> Session {
        signInCount += 1
        if let signInError { throw signInError }
        return session
    }

    func signOut(token: String) async throws {
        signOutCount += 1
        if let signOutError { throw signOutError }
    }

    // MARK: - Test control

    func failSignIn(with error: Error) { signInError = error }
    func failSignOut(with error: Error) { signOutError = error }

    func signIns() -> Int { signInCount }
    func signOuts() -> Int { signOutCount }

    private let session: Session
    private var signInError: Error?
    private var signOutError: Error?
    private var signInCount = 0
    private var signOutCount = 0
}

actor FakeCredentialDatastore: CredentialDatastore {

    init(stored: Session? = nil) {
        self.stored = stored
    }

    func save(_ session: Session) async throws {
        if let saveError { throw saveError }
        stored = session
    }

    func storedSession() async throws -> Session? {
        if let readError { throw readError }
        return stored
    }

    func clear() async throws {
        if let clearError { throw clearError }
        stored = nil
        clearCount += 1
    }

    // MARK: - Test control

    func failSaves(with error: Error) { saveError = error }
    func failReads(with error: Error) { readError = error }
    func failClears(with error: Error) { clearError = error }

    func current() -> Session? { stored }
    func clears() -> Int { clearCount }

    private var stored: Session?
    private var saveError: Error?
    private var readError: Error?
    private var clearError: Error?
    private var clearCount = 0
}
