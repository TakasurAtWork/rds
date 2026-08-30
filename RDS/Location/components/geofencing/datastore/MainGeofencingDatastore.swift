import Foundation

/// `GeofencingDatastore` over a generic `KeyedDatastore`, holding one
/// authoritative record of every monitored region.
actor MainGeofencingDatastore {

    init(coreDatastore: any KeyedDatastore) {
        self.coreDatastore = coreDatastore
    }

    private func hydrated() async throws -> [String: GeofenceRegion] {
        if let index {
            return index
        }
        let stored: [String: GeofenceRegion]? = try await coreDatastore.get(with: Self.indexKey)
        index = stored ?? [:]
        return stored ?? [:]
    }

    private func commit(_ snapshot: [String: GeofenceRegion]) async throws {
        index = snapshot
        try await coreDatastore.save(snapshot, for: Self.indexKey)
    }

    private static let indexKey = "geofence-regions"

    private let coreDatastore: any KeyedDatastore
    private var index: [String: GeofenceRegion]?
}

extension MainGeofencingDatastore: GeofencingDatastore {

    func monitoredRegions() async throws -> [GeofenceRegion] {
        try await hydrated().values.sorted { $0.id < $1.id }
    }

    func save(_ region: GeofenceRegion) async throws {
        var snapshot = try await hydrated()
        snapshot[region.id] = region
        try await commit(snapshot)
    }

    func remove(_ region: GeofenceRegion) async throws {
        var snapshot = try await hydrated()
        guard snapshot.removeValue(forKey: region.id) != nil else { return }
        try await commit(snapshot)
    }
}
