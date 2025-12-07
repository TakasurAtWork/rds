import Foundation

public class EventDiscoveryDependencyContainer {
    
    public init() {
        // Initialize datastores (stateful, long-lived)
        // Using file-based datastore for persistent storage across app launches
        self.eventSearchDatastore = MainEventSearchDatastore(
            coreDatastore: KeyedFileDatastore(purpose: "event-search")
        )
        
        self.eventManagementDatastore = MainEventManagementDatastore(
            coreDatastore: KeyedFileDatastore(purpose: "event-management")
        )
    }
    
    // MARK: - Public Factory Methods
    
    /// Creates a new EventSearchRepository instance
    /// Repositories are ephemeral and should be created as needed
    public func makeEventSearchRepository() -> EventSearchRepository {
        MainEventSearchRepository(
            datastore: self.eventSearchDatastore,
            service: makeEventSearchService()
        )
    }
    
    /// Creates a new EventManagementRepository instance
    /// Repositories are ephemeral and should be created as needed
    public func makeEventManagementRepository() -> EventManagementRepository {
        MainEventManagementRepository(
            datastore: self.eventManagementDatastore,
            service: makeEventManagementService()
        )
    }
    
    // MARK: - Private Factory Methods
    
    private func makeEventSearchService() -> EventSearchService {
        StaticEventSearchService()
    }
    
    private func makeEventManagementService() -> EventManagementService {
        StaticEventManagementService()
    }
    
    // MARK: - Private Properties (Stateful Components)
    
    private let eventSearchDatastore: EventSearchDatastore
    private let eventManagementDatastore: EventManagementDatastore
}