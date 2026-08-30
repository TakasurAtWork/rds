import Foundation
import CoreLocation

/// Builds the Location framework's components and owns their state.
///
/// **Documented deviation.** This container is `@MainActor`, so its factories -
/// while still synchronous, as the guide requires - can only be called from the
/// main actor. `CLLocationManager` is main-affine and its delegate callbacks must
/// land in one predictable isolation domain, so the alternative is a lock around
/// every piece of request bookkeeping in the Service.
///
/// What matters is that the *products* stay unrestricted: every Repository handed
/// out here is `Sendable` and callable from any task. The isolation stops at the
/// container.
///
/// Both platform managers are created here, one per component. They are not
/// shared, because `CLLocationManager` has a single `delegate` slot and two
/// components attaching to it means the second silently steals the first's
/// callbacks.
@MainActor
public final class LocationDependencyContainer {

    public init(
        logProvider: any LoggingProvider,
        dateProvider: any DateProvider
    ) {
        self.logProvider = logProvider

        self.locationService = CoreLocationService(locationManager: CLLocationManager())
        self.locationDatastore = MainLocationDatastore()

        self.geocodingService = CoreLocationGeocodingService()
        self.geocodingDatastore = MainGeocodingDatastore(
            coreDatastore: KeyedExpiringDatastore(
                wrapping: KeyedTwoLevelDatastore(
                    levelOne: KeyedMemoryDatastore(),
                    levelTwo: KeyedFileDatastore(purpose: "geocoding", logProvider: logProvider)
                ),
                timeToLive: Self.geocodingTimeToLive,
                dateProvider: dateProvider
            )
        )

        self.geofencingService = CoreLocationGeofencingService()
        self.geofencingDatastore = MainGeofencingDatastore(
            coreDatastore: KeyedFileDatastore(purpose: "geofencing", logProvider: logProvider)
        )
    }

    // MARK: - Public Factory Methods

    public func makeLocationRepository() -> any LocationRepository {
        makeMainLocationRepository()
    }

    /// What other frameworks receive when they need coordinates.
    public func makeCurrentLocationProvider() -> any CurrentLocationProvider {
        makeMainLocationRepository()
    }

    public func makeGeocodingRepository() -> any GeocodingRepository {
        MainGeocodingRepository(
            datastore: geocodingDatastore,
            service: geocodingService,
            logProvider: logProvider
        )
    }

    public func makeGeofencingRepository() -> any GeofencingRepository {
        MainGeofencingRepository(
            datastore: geofencingDatastore,
            service: geofencingService,
            logProvider: logProvider
        )
    }

    // MARK: - Private Factory Methods

    private func makeMainLocationRepository() -> MainLocationRepository {
        MainLocationRepository(
            datastore: locationDatastore,
            service: locationService,
            logProvider: logProvider
        )
    }

    // MARK: - Private Properties

    private static let geocodingTimeToLive: TimeInterval = 7 * 24 * 60 * 60

    private let logProvider: any LoggingProvider
    private let locationService: any LocationService
    private let locationDatastore: any LocationDatastore
    private let geocodingService: any GeocodingService
    private let geocodingDatastore: any GeocodingDatastore
    private let geofencingService: any GeofencingService
    private let geofencingDatastore: any GeofencingDatastore
}
