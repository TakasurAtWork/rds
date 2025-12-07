import Foundation

actor MainEventSearchDatastore {
    init(coreDatastore: KeyedDatastore) {
        self.coreDatastore = coreDatastore
    }
    
    private let coreDatastore: KeyedDatastore
}

extension MainEventSearchDatastore: EventSearchDatastore {
    func get(byId id: String) async throws -> Event? {
        try await coreDatastore.get(with: id)
    }
    
    func save(_ event: Event) async throws {
        try await coreDatastore.save(event, for: event.id)
    }
}