import Foundation
import Security

/// Keychain-backed `CredentialDatastore`.
///
/// This is implemented rather than stubbed on purpose. The previous version's
/// `store` and `clear` were empty bodies with a "in a real app this would use
/// Keychain" comment, so it reported success while discarding what it was given:
/// sign-in appeared to persist and silently did not. A stub that cannot work
/// should fail loudly, not return normally.
struct KeychainCredentialDatastore: CredentialDatastore {

    init(service: String) {
        self.service = service
    }

    func save(_ session: Session) async throws {
        let data: Data
        do {
            data = try JSONEncoder().encode(session)
        } catch {
            throw CredentialDatastoreError.malformedStoredCredential(inner: error)
        }

        // Replace rather than add: a second sign-in for the same account would
        // otherwise fail with errSecDuplicateItem.
        try await clear()

        let attributes: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: session.username,
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock,
        ]

        let status = SecItemAdd(attributes as CFDictionary, nil)
        guard status == errSecSuccess else {
            throw CredentialDatastoreError.keychain(status: status)
        }
    }

    func storedSession() async throws -> Session? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)

        if status == errSecItemNotFound {
            return nil
        }
        guard status == errSecSuccess else {
            throw CredentialDatastoreError.keychain(status: status)
        }
        guard let data = item as? Data else {
            throw CredentialDatastoreError.malformedStoredCredential(inner: nil)
        }

        do {
            return try JSONDecoder().decode(Session.self, from: data)
        } catch {
            throw CredentialDatastoreError.malformedStoredCredential(inner: error)
        }
    }

    func clear() async throws {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
        ]

        let status = SecItemDelete(query as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw CredentialDatastoreError.keychain(status: status)
        }
    }

    private let service: String
}
