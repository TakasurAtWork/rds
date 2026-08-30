import Foundation

/// Coordinates the session store, the durable credential store, and the
/// authentication Service.
struct MainAuthenticationRepository: AuthenticationRepository {

    init(
        sessionDatastore: any SessionDatastore,
        credentialDatastore: any CredentialDatastore,
        service: any AuthenticationService,
        logProvider: any LoggingProvider
    ) {
        self.sessionDatastore = sessionDatastore
        self.credentialDatastore = credentialDatastore
        self.service = service
        self.logProvider = logProvider
    }

    func restoreSession() async throws -> Session? {
        guard let stored = try await callDatastore({ try await credentialDatastore.storedSession() }) else {
            return nil
        }
        await sessionDatastore.save(stored)
        return stored
    }

    func signIn(username: String, password: String) async throws -> Session {
        let session = try await callService { try await service.signIn(username: username, password: password) }

        // Persist before publishing: a session visible to the app but absent
        // from durable storage would silently vanish on the next launch.
        try await callDatastore { try await credentialDatastore.save(session) }
        await sessionDatastore.save(session)

        return session
    }

    func signOut() async throws {
        guard let session = await sessionDatastore.currentSession() else {
            throw AuthenticationError.notSignedIn
        }

        // A failure to tell the server must not trap the user in a signed-in
        // state on this device. Revoking remotely is best-effort; clearing
        // locally is not optional.
        do {
            try await service.signOut(token: session.token)
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            await logProvider.warning(
                "authentication: remote sign-out failed, clearing local session anyway - \(String(describing: error))"
            )
        }

        try await callDatastore { try await credentialDatastore.clear() }
        await sessionDatastore.clear()
    }

    func currentSession() async -> Session? {
        await sessionDatastore.currentSession()
    }

    func observeSession() async -> AsyncStream<Session?> {
        await sessionDatastore.changes()
    }

    // MARK: - Private

    private func callService<T>(_ work: () async throws -> T) async throws -> T {
        do {
            return try await work()
        } catch let error as CancellationError {
            throw error
        } catch let error as AuthenticationError {
            throw error
        } catch {
            throw AuthenticationError.service(inner: error)
        }
    }

    private func callDatastore<T>(_ work: () async throws -> T) async throws -> T {
        do {
            return try await work()
        } catch let error as CancellationError {
            throw error
        } catch let error as AuthenticationError {
            throw error
        } catch {
            throw AuthenticationError.datastore(inner: error)
        }
    }

    private let sessionDatastore: any SessionDatastore
    private let credentialDatastore: any CredentialDatastore
    private let service: any AuthenticationService
    private let logProvider: any LoggingProvider
}
