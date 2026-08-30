//
//  AppDependencyContainer.swift
//  RDS
//

import Foundation

/// The application's root Dependency Container.
///
/// Owns exactly one instance of each framework container, constructed eagerly at
/// launch. There is deliberately no `shared` singleton: the guide's whole case
/// for Providers is that a component should be handed what it needs rather than
/// reach for a global, and a reference implementation that ships
/// `AppDependencyContainer.shared` teaches the opposite. The single instance is
/// created once in `RDSApp` and passed down through the SwiftUI environment.
///
/// Children are `let`, not `lazy var`. A `lazy var` on a shared container is a
/// data race - two tasks touching it for the first time can both run the
/// initialiser - and the object it duplicates is precisely the one that must be
/// unique, because it owns a framework's Datastores.
///
/// `@MainActor` because one of its children must be (see
/// `LocationDependencyContainer`). Everything it hands out is `Sendable` and
/// usable from any task.
@MainActor
public final class AppDependencyContainer {

    public init(
        logProvider: any LoggingProvider,
        dateProvider: any DateProvider,
        eventSearchAPIKeyProvider: any EventSearchAPIKeyProvider,
        keychainService: String
    ) {
        self.eventDiscoveryDependencyContainer = EventDiscoveryDependencyContainer(
            eventSearchAPIKeyProvider: eventSearchAPIKeyProvider,
            logProvider: logProvider,
            dateProvider: dateProvider
        )

        self.authenticationDependencyContainer = AuthenticationDependencyContainer(
            keychainService: keychainService,
            logProvider: logProvider,
            dateProvider: dateProvider
        )

        self.locationDependencyContainer = LocationDependencyContainer(
            logProvider: logProvider,
            dateProvider: dateProvider
        )
    }

    // MARK: - Repository Factories

    public func makeEventSearchRepository() -> any EventSearchRepository {
        eventDiscoveryDependencyContainer.makeEventSearchRepository()
    }

    public func makeEventManagementRepository() -> any EventManagementRepository {
        eventDiscoveryDependencyContainer.makeEventManagementRepository()
    }

    public func makeAuthenticationRepository() -> any AuthenticationRepository {
        authenticationDependencyContainer.makeAuthenticationRepository()
    }

    public func makeLocationRepository() -> any LocationRepository {
        locationDependencyContainer.makeLocationRepository()
    }

    public func makeGeocodingRepository() -> any GeocodingRepository {
        locationDependencyContainer.makeGeocodingRepository()
    }

    public func makeGeofencingRepository() -> any GeofencingRepository {
        locationDependencyContainer.makeGeofencingRepository()
    }

    // MARK: - Cross-framework Providers
    //
    // Published as Provider protocols so one framework can be fed by another
    // without either one naming the other's concrete types.

    public func makeCurrentLocationProvider() -> any CurrentLocationProvider {
        locationDependencyContainer.makeCurrentLocationProvider()
    }

    public func makeCurrentUserProvider() -> any CurrentUserProvider {
        authenticationDependencyContainer.makeCurrentUserProvider()
    }

    // MARK: - Private Properties

    private let eventDiscoveryDependencyContainer: EventDiscoveryDependencyContainer
    private let authenticationDependencyContainer: AuthenticationDependencyContainer
    private let locationDependencyContainer: LocationDependencyContainer
}
