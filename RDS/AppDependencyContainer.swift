//
//  AppDependencyContainer.swift
//  RDS
//
//  Created by Takasur Azeem on 12/7/25.
//

import Foundation

/// App-level Dependency Container that manages all framework-level dependency containers
/// Holds references to various framework dependency containers following the RDS architecture
public class AppDependencyContainer {
    
    // MARK: - Shared Instance
    
    /// Singleton instance - there should only be one AppDependencyContainer per app
    public static let shared = AppDependencyContainer()
    
    // MARK: - Framework Dependency Containers
    
    /// Event Discovery framework dependency container
    /// Manages all RDS components related to event discovery
    public lazy var eventDiscoveryDependencyContainer: EventDiscoveryDependencyContainer = {
        EventDiscoveryDependencyContainer()
    }()
    
    /// Authentication framework dependency container
    /// Manages all authentication and user session components
    public lazy var authenticationDependencyContainer: AuthenticationDependencyContainer = {
        AuthenticationDependencyContainer()
    }()
    
    /// Location framework dependency container
    /// Manages all location services and geofencing components
    public lazy var locationDependencyContainer: LocationDependencyContainer = {
        LocationDependencyContainer()
    }()
    
    /// View dependency container
    /// Manages ViewModels and their dependencies
    @MainActor
    public lazy var viewDependencyContainer: ViewDependencyContainer = {
        ViewDependencyContainer(appDependencyContainer: self)
    }()
    
    // MARK: - Initialization
    
    private init() {
        // Private initializer to enforce singleton pattern
    }
    
    // MARK: - Convenience Methods
    
    /// Convenience method to get an EventSearchRepository
    /// This demonstrates how the app can easily access repositories through the container hierarchy
    public func makeEventSearchRepository() -> EventSearchRepository {
        return eventDiscoveryDependencyContainer.makeEventSearchRepository()
    }
    
    /// Convenience method to get an EventManagementRepository
    public func makeEventManagementRepository() -> EventManagementRepository {
        return eventDiscoveryDependencyContainer.makeEventManagementRepository()
    }
    
    /// Convenience method to get a LocationService
    public func makeLocationService() -> LocationService {
        return locationDependencyContainer.makeLocationService()
    }
    
    /// Convenience method to get an AuthenticationService
    public func makeAuthenticationService() -> AuthenticationService {
        return authenticationDependencyContainer.makeAuthenticationService()
    }
}