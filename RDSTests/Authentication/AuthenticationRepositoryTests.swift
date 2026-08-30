import Testing
import Foundation
@testable import RDS

@Suite("Authentication Repository")
struct AuthenticationRepositoryTests {

    @Test("Signing in persists the session before publishing it")
    func signInPersistsThenPublishes() async throws {
        let session = makeSession()
        let credentials = FakeCredentialDatastore()
        let sessionDatastore = MainSessionDatastore()
        let repository = makeRepository(
            sessionDatastore: sessionDatastore,
            credentials: credentials,
            service: FakeAuthenticationService(session: session)
        )

        let result = try await repository.signIn(username: "ada", password: "secret")

        #expect(result == session)
        #expect(await credentials.current() == session)
        #expect(await sessionDatastore.currentSession() == session)
    }

    @Test("A failed credential write fails the sign-in rather than reporting a session that will vanish")
    func credentialWriteFailureFailsSignIn() async throws {
        struct KeychainDenied: Error {}
        let credentials = FakeCredentialDatastore()
        await credentials.failSaves(with: KeychainDenied())
        let sessionDatastore = MainSessionDatastore()
        let repository = makeRepository(
            sessionDatastore: sessionDatastore,
            credentials: credentials,
            service: FakeAuthenticationService(session: makeSession())
        )

        let thrown = await #expect(throws: AuthenticationError.self) {
            try await repository.signIn(username: "ada", password: "secret")
        }

        guard case .datastore = try #require(thrown) else {
            Issue.record("expected .datastore, got \(String(describing: thrown))")
            return
        }
        #expect(await sessionDatastore.currentSession() == nil)
    }

    @Test("A restored session is republished")
    func restoreRepublishesStoredSession() async throws {
        let session = makeSession()
        let sessionDatastore = MainSessionDatastore()
        let repository = makeRepository(
            sessionDatastore: sessionDatastore,
            credentials: FakeCredentialDatastore(stored: session),
            service: FakeAuthenticationService(session: session)
        )

        let restored = try await repository.restoreSession()

        #expect(restored == session)
        #expect(await sessionDatastore.currentSession() == session)
    }

    @Test("Nothing stored means no session, not an error")
    func restoreWithNothingStored() async throws {
        let repository = makeRepository(
            sessionDatastore: MainSessionDatastore(),
            credentials: FakeCredentialDatastore(stored: nil),
            service: FakeAuthenticationService(session: makeSession())
        )

        #expect(try await repository.restoreSession() == nil)
    }

    /// A network failure must not be able to trap someone in a signed-in state.
    @Test("Sign-out clears locally even when the remote call fails")
    func signOutClearsLocallyOnServiceFailure() async throws {
        struct Offline: Error {}
        let session = makeSession()
        let credentials = FakeCredentialDatastore(stored: session)
        let sessionDatastore = MainSessionDatastore()
        await sessionDatastore.save(session)
        let service = FakeAuthenticationService(session: session)
        await service.failSignOut(with: Offline())
        let logProvider = RecordingLoggingProvider()
        let repository = makeRepository(
            sessionDatastore: sessionDatastore,
            credentials: credentials,
            service: service,
            logProvider: logProvider
        )

        try await repository.signOut()

        #expect(await sessionDatastore.currentSession() == nil)
        #expect(await credentials.current() == nil)
        // Best-effort, but never silent.
        #expect(await logProvider.recordedWarnings().isEmpty == false)
    }

    @Test("Signing out when nobody is signed in reports notSignedIn")
    func signOutWithoutSessionFails() async throws {
        let repository = makeRepository(
            sessionDatastore: MainSessionDatastore(),
            credentials: FakeCredentialDatastore(),
            service: FakeAuthenticationService(session: makeSession())
        )

        let thrown = await #expect(throws: AuthenticationError.self) {
            try await repository.signOut()
        }

        guard case .notSignedIn = try #require(thrown) else {
            Issue.record("expected .notSignedIn, got \(String(describing: thrown))")
            return
        }
    }

    @Test("Invalid credentials surface as invalidCredentials, not as a generic service error")
    func invalidCredentialsArePreserved() async throws {
        let service = FakeAuthenticationService(session: makeSession())
        await service.failSignIn(with: AuthenticationError.invalidCredentials)
        let repository = makeRepository(
            sessionDatastore: MainSessionDatastore(),
            credentials: FakeCredentialDatastore(),
            service: service
        )

        let thrown = await #expect(throws: AuthenticationError.self) {
            try await repository.signIn(username: "ada", password: "wrong")
        }

        guard case .invalidCredentials = try #require(thrown) else {
            Issue.record("expected .invalidCredentials, got \(String(describing: thrown))")
            return
        }
    }

    /// Regression: session state was exposed through `@Published` on a class that
    /// did not conform to `ObservableObject`, so nothing could observe it and a
    /// sign-out elsewhere left other screens showing a signed-in user.
    @Test("Session changes are observable")
    func sessionChangesAreObservable() async throws {
        let session = makeSession()
        let sessionDatastore = MainSessionDatastore()
        let repository = makeRepository(
            sessionDatastore: sessionDatastore,
            credentials: FakeCredentialDatastore(),
            service: FakeAuthenticationService(session: session)
        )

        var iterator = await repository.observeSession().makeAsyncIterator()
        let initial = await iterator.next()
        #expect(initial == .some(nil))

        _ = try await repository.signIn(username: "ada", password: "secret")

        let afterSignIn = await iterator.next()
        #expect(afterSignIn??.username == "ada")
    }

    // MARK: - Helpers

    private func makeSession() -> Session {
        Session(
            username: "ada",
            token: "token-123",
            signedInAt: Date(timeIntervalSinceReferenceDate: 0)
        )
    }

    private func makeRepository(
        sessionDatastore: any SessionDatastore,
        credentials: any CredentialDatastore,
        service: any AuthenticationService,
        logProvider: any LoggingProvider = RecordingLoggingProvider()
    ) -> any AuthenticationRepository {
        MainAuthenticationRepository(
            sessionDatastore: sessionDatastore,
            credentialDatastore: credentials,
            service: service,
            logProvider: logProvider
        )
    }
}
