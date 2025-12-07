//
//  AuthenticationDependencyContainer.swift
//  RDS
//
//  Created by Takasur Azeem on 12/7/25.
//

import Foundation

/// Authentication-level Dependency Container that manages authentication-related components
/// This container handles user authentication, session management, and related services
public class AuthenticationDependencyContainer {
    
    // MARK: - Initialization
    
    public init() {
        // Initialize stateful components
        self.sessionManager = SessionManager()
    }
    
    // MARK: - Public Factory Methods
    
    /// Creates a new AuthenticationService instance
    /// Services are ephemeral and should be created as needed
    public func makeAuthenticationService() -> AuthenticationService {
        MainAuthenticationService(
            sessionManager: self.sessionManager,
            credentialStore: makeCredentialStore()
        )
    }
    
    /// Creates a new UserProfileService instance
    public func makeUserProfileService() -> UserProfileService {
        MainUserProfileService(
            sessionManager: self.sessionManager
        )
    }
    
    // MARK: - Private Factory Methods
    
    private func makeCredentialStore() -> CredentialStore {
        KeychainCredentialStore()
    }
    
    // MARK: - Private Properties (Stateful Components)
    
    /// Session manager maintains user session state
    private let sessionManager: SessionManager
}

// MARK: - Supporting Types

/// Protocol for authentication services
public protocol AuthenticationService {
    func login(username: String, password: String) async throws -> Bool
    func logout() async throws
    func isAuthenticated() -> Bool
}

/// Main implementation of AuthenticationService
public class MainAuthenticationService: AuthenticationService {
    private let sessionManager: SessionManager
    private let credentialStore: CredentialStore
    
    init(sessionManager: SessionManager, credentialStore: CredentialStore) {
        self.sessionManager = sessionManager
        self.credentialStore = credentialStore
    }
    
    public func login(username: String, password: String) async throws -> Bool {
        // Simulate authentication - in a real app, this would call an API
        try await Task.sleep(nanoseconds: 500_000_000) // 0.5 seconds
        
        // Store credentials securely
        try credentialStore.store(username: username, password: password)
        
        // Update session
        sessionManager.setAuthenticated(true)
        sessionManager.setUsername(username)
        
        return true
    }
    
    public func logout() async throws {
        // Clear credentials
        try credentialStore.clear()
        
        // Clear session
        sessionManager.setAuthenticated(false)
        sessionManager.setUsername(nil)
    }
    
    public func isAuthenticated() -> Bool {
        return sessionManager.isAuthenticated
    }
}

/// Protocol for user profile services
public protocol UserProfileService {
    func getCurrentUser() -> String?
}

/// Main implementation of UserProfileService
public class MainUserProfileService: UserProfileService {
    private let sessionManager: SessionManager
    
    init(sessionManager: SessionManager) {
        self.sessionManager = sessionManager
    }
    
    public func getCurrentUser() -> String? {
        return sessionManager.username
    }
}

/// Session manager maintains authentication state
public class SessionManager {
    @Published public private(set) var isAuthenticated: Bool = false
    @Published public private(set) var username: String?
    
    func setAuthenticated(_ authenticated: Bool) {
        self.isAuthenticated = authenticated
    }
    
    func setUsername(_ username: String?) {
        self.username = username
    }
}

/// Protocol for credential storage
public protocol CredentialStore {
    func store(username: String, password: String) throws
    func clear() throws
}

/// Keychain-based credential store (simplified for example)
public class KeychainCredentialStore: CredentialStore {
    public func store(username: String, password: String) throws {
        // In a real app, this would use Keychain Services
        // For now, this is a placeholder
    }
    
    public func clear() throws {
        // In a real app, this would clear from Keychain
        // For now, this is a placeholder
    }
}