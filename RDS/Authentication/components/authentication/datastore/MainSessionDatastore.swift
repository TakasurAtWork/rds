import Foundation

/// In-memory `SessionDatastore`.
///
/// Session state is deliberately volatile - the durable half is the token in
/// `CredentialDatastore`, which the Repository uses to restore a session at
/// launch.
actor MainSessionDatastore {

    init() {}

    private func removeObserver(_ id: UUID) {
        observers[id] = nil
    }

    private func broadcast() {
        for continuation in observers.values {
            continuation.yield(session)
        }
    }

    private var session: Session?
    private var observers: [UUID: AsyncStream<Session?>.Continuation] = [:]
}

extension MainSessionDatastore: SessionDatastore {

    func currentSession() async -> Session? {
        session
    }

    func save(_ session: Session) async {
        self.session = session
        broadcast()
    }

    func clear() async {
        session = nil
        broadcast()
    }

    func changes() async -> AsyncStream<Session?> {
        let id = UUID()
        let current = session

        return AsyncStream { continuation in
            observers[id] = continuation
            continuation.yield(current)
            continuation.onTermination = { [weak self] _ in
                Task { await self?.removeObserver(id) }
            }
        }
    }
}

/// The session store is also how other frameworks learn who the user is, without
/// depending on the Authentication framework's types.
///
/// This is the pattern the guide prescribes for one component needing another:
/// conform the owner of the state to a Provider protocol and hand it over *as*
/// that Provider, rather than passing a concrete `MainSessionDatastore` around.
extension MainSessionDatastore: CurrentUserProvider {
    func getCurrentUsername() async -> String? {
        session?.username
    }
}
