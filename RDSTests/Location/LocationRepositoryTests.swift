import Testing
import Foundation
import CoreLocation
@testable import RDS

@Suite("Location Repository")
struct LocationRepositoryTests {

    @Test("A successful fix is recorded as the last known location")
    func successRecordsLastKnown() async throws {
        let datastore = MainLocationDatastore()
        let repository = makeRepository(
            datastore: datastore,
            service: FakeLocationService(coordinate: Self.sanFrancisco)
        )

        let coordinate = try await repository.currentLocation()

        #expect(coordinate.latitude == Self.sanFrancisco.latitude)
        #expect(await datastore.lastKnownLocation()?.latitude == Self.sanFrancisco.latitude)
    }

    /// The guide names a "Service is the source of truth, Datastore is the
    /// fallback" variant but never designs it, and warns that such a fallback must
    /// not become log-and-forget. Hence the assertion on the warning.
    @Test("A failure falls back to the last known location, and says so")
    func failureFallsBackAndReports() async throws {
        struct NoSignal: Error {}
        let datastore = MainLocationDatastore()
        await datastore.save(Self.sanFrancisco)
        let service = FakeLocationService(coordinate: Self.sanFrancisco)
        await service.fail(with: NoSignal())
        let logProvider = RecordingLoggingProvider()
        let repository = makeRepository(
            datastore: datastore,
            service: service,
            logProvider: logProvider
        )

        let coordinate = try await repository.currentLocation()

        #expect(coordinate.latitude == Self.sanFrancisco.latitude)
        #expect(await logProvider.recordedWarnings().isEmpty == false)
    }

    @Test("A failure with nothing cached surfaces the failure")
    func failureWithoutFallbackThrows() async throws {
        struct NoSignal: Error {}
        let service = FakeLocationService(coordinate: Self.sanFrancisco)
        await service.fail(with: NoSignal())
        let repository = makeRepository(datastore: MainLocationDatastore(), service: service)

        await #expect(throws: LocationError.self) {
            try await repository.currentLocation()
        }
    }

    @Test("Denied authorisation is reported without asking the platform for a fix")
    func deniedAuthorisationShortCircuits() async throws {
        let service = FakeLocationService(coordinate: Self.sanFrancisco, status: .denied)
        let repository = makeRepository(datastore: MainLocationDatastore(), service: service)

        let thrown = await #expect(throws: LocationError.self) {
            try await repository.currentLocation()
        }

        guard case .permissionDenied = try #require(thrown) else {
            Issue.record("expected .permissionDenied, got \(String(describing: thrown))")
            return
        }
        #expect(await service.calls() == 0)
    }

    @Test("Permission reports true only when authorised")
    func permissionReflectsStatus() async throws {
        let granted = makeRepository(
            datastore: MainLocationDatastore(),
            service: FakeLocationService(coordinate: Self.sanFrancisco, status: .authorizedWhenInUse)
        )
        let refused = makeRepository(
            datastore: MainLocationDatastore(),
            service: FakeLocationService(coordinate: Self.sanFrancisco, status: .denied)
        )

        #expect(await granted.requestPermission() == true)
        #expect(await refused.requestPermission() == false)
    }

    /// The repository is what other frameworks receive as a
    /// `CurrentLocationProvider`, so they inherit the permission check and the
    /// fallback rather than a raw cached value.
    @Test("The repository serves as the framework's CurrentLocationProvider")
    func repositoryActsAsProvider() async throws {
        let provider: any CurrentLocationProvider = MainLocationRepository(
            datastore: MainLocationDatastore(),
            service: FakeLocationService(coordinate: Self.sanFrancisco),
            logProvider: RecordingLoggingProvider()
        )

        let coordinate = try await provider.getCurrentLocation()
        #expect(coordinate.longitude == Self.sanFrancisco.longitude)
    }

    // MARK: - Helpers

    private static let sanFrancisco = CLLocationCoordinate2D(latitude: 37.7749, longitude: -122.4194)

    private func makeRepository(
        datastore: any LocationDatastore,
        service: any LocationService,
        logProvider: any LoggingProvider = RecordingLoggingProvider()
    ) -> MainLocationRepository {
        MainLocationRepository(
            datastore: datastore,
            service: service,
            logProvider: logProvider
        )
    }
}

@Suite("Geocoding Datastore")
struct GeocodingDatastoreTests {

    /// Keying on raw coordinates means a metre of GPS jitter produces a fresh key,
    /// so the cache never hits and grows without bound.
    @Test("Coordinates a few metres apart share a cache entry")
    func nearbyCoordinatesShareAKey() async throws {
        let datastore = MainGeocodingDatastore(coreDatastore: FakeKeyedDatastore())
        let first = CLLocationCoordinate2D(latitude: 37.774900, longitude: -122.419400)
        let jittered = CLLocationCoordinate2D(latitude: 37.774912, longitude: -122.419388)

        try await datastore.save("San Francisco", for: first)

        #expect(try await datastore.description(for: jittered) == "San Francisco")
    }

    @Test("Coordinates in different places do not share a cache entry")
    func distantCoordinatesDoNotShareAKey() async throws {
        let datastore = MainGeocodingDatastore(coreDatastore: FakeKeyedDatastore())
        let sanFrancisco = CLLocationCoordinate2D(latitude: 37.7749, longitude: -122.4194)
        let oakland = CLLocationCoordinate2D(latitude: 37.8044, longitude: -122.2712)

        try await datastore.save("San Francisco", for: sanFrancisco)

        #expect(try await datastore.description(for: oakland) == nil)
    }
}
