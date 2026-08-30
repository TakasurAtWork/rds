import Foundation

/// Builds the Event Discovery framework's components and owns the state they
/// share.
///
/// Only Repository factories are `public`: a consumer of this framework asks for
/// a Repository and gets one, with no way to reach past it to the Service or the
/// Datastore. Exposing `makeEventSearchService()` publicly would let callers
/// bypass caching and business rules entirely.
///
/// Every external dependency arrives through `init`, and every factory is
/// synchronous so a Repository can be built from a non-async context. Datastores
/// are `let`, constructed once here - the container is the single owner of this
/// framework's state, and a second instance of it would mean a second cache
/// silently disagreeing with the first.
public final class EventDiscoveryDependencyContainer: Sendable {

    public init(
        eventSearchAPIKeyProvider: any EventSearchAPIKeyProvider,
        logProvider: any LoggingProvider,
        dateProvider: any DateProvider
    ) {
        self.eventSearchAPIKeyProvider = eventSearchAPIKeyProvider
        self.logProvider = logProvider

        // Search results are a cache of someone else's catalogue: memory in
        // front of disk, and stale after fifteen minutes. Composing the store is
        // what sets that policy - neither the Repository nor its callers can
        // tell, and changing it touches only this expression.
        self.eventSearchDatastore = MainEventSearchDatastore(
            coreDatastore: KeyedExpiringDatastore(
                wrapping: KeyedTwoLevelDatastore(
                    levelOne: KeyedMemoryDatastore(),
                    levelTwo: KeyedFileDatastore(
                        purpose: "event-search",
                        logProvider: logProvider
                    )
                ),
                timeToLive: Self.eventSearchTimeToLive,
                dateProvider: dateProvider
            )
        )

        // The user's own events are not a cache and must not expire.
        self.eventManagementDatastore = MainEventManagementDatastore(
            coreDatastore: KeyedFileDatastore(
                purpose: "event-management",
                logProvider: logProvider
            )
        )
    }

    // MARK: - Public Factory Methods

    public func makeEventSearchRepository() -> any EventSearchRepository {
        MainEventSearchRepository(
            datastore: eventSearchDatastore,
            service: makeEventSearchService(),
            logProvider: logProvider
        )
    }

    public func makeEventManagementRepository() -> any EventManagementRepository {
        MainEventManagementRepository(
            datastore: eventManagementDatastore,
            service: makeEventManagementService()
        )
    }

    // MARK: - Private Factory Methods

    private func makeEventSearchService() -> any EventSearchService {
        StaticEventSearchService(apiKeyProvider: eventSearchAPIKeyProvider)
    }

    private func makeEventManagementService() -> any EventManagementService {
        StaticEventManagementService()
    }

    // MARK: - Private Properties

    private static let eventSearchTimeToLive: TimeInterval = 15 * 60

    private let eventSearchAPIKeyProvider: any EventSearchAPIKeyProvider
    private let logProvider: any LoggingProvider
    private let eventSearchDatastore: any EventSearchDatastore
    private let eventManagementDatastore: any EventManagementDatastore
}
