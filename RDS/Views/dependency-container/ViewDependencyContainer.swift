//
//  ViewDependencyContainer.swift
//  RDS
//
//  Created by Takasur Azeem on 12/7/25.
//

import Foundation

/// View-level Dependency Container that manages ViewModels and their dependencies
/// This container is responsible for creating and configuring ViewModels with their required dependencies
@MainActor
public class ViewDependencyContainer {
    
    // MARK: - Dependencies
    
    private let appDependencyContainer: AppDependencyContainer
    
    // MARK: - Initialization
    
    public init(appDependencyContainer: AppDependencyContainer) {
        self.appDependencyContainer = appDependencyContainer
    }
    
    // MARK: - ViewModel Factory Methods
    
    /// Creates a new HomeViewModel instance with required dependencies
    /// ViewModels are ephemeral and should be created as needed
    public func makeHomeViewModel() -> HomeViewModel {
        HomeViewModel(
            eventSearchRepository: appDependencyContainer.makeEventSearchRepository(),
            eventManagementRepository: appDependencyContainer.makeEventManagementRepository()
        )
    }
    
    /// Creates a new MapViewModel instance with required dependencies
    public func makeMapViewModel() -> MapViewModel {
        MapViewModel(
            eventSearchRepository: appDependencyContainer.makeEventSearchRepository(),
            eventManagementRepository: appDependencyContainer.makeEventManagementRepository()
        )
    }
    
    /// Creates a new SettingsViewModel instance with required dependencies
    public func makeSettingsViewModel() -> SettingsViewModel {
        SettingsViewModel(
            authenticationService: appDependencyContainer.authenticationDependencyContainer.makeAuthenticationService()
        )
    }
}