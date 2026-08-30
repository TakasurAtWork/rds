import Foundation

/// Failures raised by a `CredentialDatastore`.
public enum CredentialDatastoreError: Error {
    case keychain(status: OSStatus)
    case malformedStoredCredential(inner: Error?)
}
