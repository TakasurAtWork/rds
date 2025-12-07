//
//  SettingsViewModel.swift
//  RDS
//
//  Created by Takasur Azeem on 12/7/25.
//

import Foundation

@MainActor
public class SettingsViewModel: ObservableObject {
    @Published var isLoggedIn = false
    @Published var errorMessage: String?
    
    // MARK: - Dependencies
    
    private let authenticationService: AuthenticationService
    
    // MARK: - Initialization
    
    init(authenticationService: AuthenticationService) {
        self.authenticationService = authenticationService
        self.isLoggedIn = authenticationService.isAuthenticated()
    }
    
    // MARK: - Public Methods
    
    func login(username: String, password: String) async {
        errorMessage = nil
        
        do {
            let success = try await authenticationService.login(username: username, password: password)
            isLoggedIn = success
        } catch {
            errorMessage = "Failed to login: \(error.localizedDescription)"
        }
    }
    
    func logout() async {
        errorMessage = nil
        
        do {
            try await authenticationService.logout()
            isLoggedIn = false
        } catch {
            errorMessage = "Failed to logout: \(error.localizedDescription)"
        }
    }
}