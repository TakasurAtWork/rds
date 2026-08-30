import Foundation

/// Builds ViewModels with the Repositories they need.
///
/// This is the seam that keeps SwiftUI code free of dependency wiring: a view
/// receives a finished ViewModel and never learns which frameworks were involved.
/// Every dependency comes from the root container's flat factory methods - no
/// reaching through one container into another's children.
@MainActor
public final class ViewDependencyContainer {

    public init(appDependencyContainer: AppDependencyContainer) {
        self.appDependencyContainer = appDependencyContainer
    }

    public func makeHomeViewModel() -> HomeViewModel {
        HomeViewModel(
            eventManagementRepository: appDependencyContainer.makeEventManagementRepository()
        )
    }

    public func makeMapViewModel() -> MapViewModel {
        MapViewModel(
            eventManagementRepository: appDependencyContainer.makeEventManagementRepository(),
            eventSearchRepository: appDependencyContainer.makeEventSearchRepository(),
            currentLocationProvider: appDependencyContainer.makeCurrentLocationProvider(),
            locationRepository: appDependencyContainer.makeLocationRepository()
        )
    }

    public func makeSettingsViewModel() -> SettingsViewModel {
        SettingsViewModel(
            authenticationRepository: appDependencyContainer.makeAuthenticationRepository()
        )
    }

    private let appDependencyContainer: AppDependencyContainer
}
