import Foundation

/// Coordinates the record of requested regions with the platform's monitoring.
struct MainGeofencingRepository: GeofencingRepository {

    init(
        datastore: any GeofencingDatastore,
        service: any GeofencingService,
        logProvider: any LoggingProvider
    ) {
        self.datastore = datastore
        self.service = service
        self.logProvider = logProvider
    }

    func startMonitoring(_ region: GeofenceRegion) async throws {
        // Ask the platform first: recording a region we failed to monitor would
        // make `monitoredRegions()` claim coverage that does not exist.
        try await callService { try await service.startMonitoring(region) }
        try await callDatastore { try await datastore.save(region) }
    }

    func stopMonitoring(_ region: GeofenceRegion) async throws {
        try await callService { try await service.stopMonitoring(region) }
        try await callDatastore { try await datastore.remove(region) }
    }

    func monitoredRegions() async throws -> [GeofenceRegion] {
        try await callDatastore { try await datastore.monitoredRegions() }
    }

    func restoreMonitoring() async throws {
        let regions = try await callDatastore { try await datastore.monitoredRegions() }

        for region in regions {
            do {
                try await service.startMonitoring(region)
            } catch let error as CancellationError {
                throw error
            } catch {
                // One region over the platform limit must not stop the rest from
                // being restored.
                await logProvider.warning(
                    "geofencing: could not restore region \(region.id) - \(String(describing: error))"
                )
            }
        }
    }

    private func callService<T>(_ work: () async throws -> T) async throws -> T {
        do {
            return try await work()
        } catch let error as CancellationError {
            throw error
        } catch let error as GeofencingError {
            throw error
        } catch {
            throw GeofencingError.service(inner: error as NSError)
        }
    }

    private func callDatastore<T>(_ work: () async throws -> T) async throws -> T {
        do {
            return try await work()
        } catch let error as CancellationError {
            throw error
        } catch let error as GeofencingError {
            throw error
        } catch {
            throw GeofencingError.service(inner: error as NSError)
        }
    }

    private let datastore: any GeofencingDatastore
    private let service: any GeofencingService
    private let logProvider: any LoggingProvider
}
