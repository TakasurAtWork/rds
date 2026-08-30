import Foundation
import CoreLocation
@testable import RDS

actor FakeLocationService: LocationService {

    init(
        coordinate: CLLocationCoordinate2D,
        status: CLAuthorizationStatus = .authorizedWhenInUse
    ) {
        self.coordinate = coordinate
        self.status = status
    }

    func currentLocation() async throws -> CLLocationCoordinate2D {
        callCount += 1
        if let error { throw error }
        return coordinate
    }

    func requestPermission() async -> CLAuthorizationStatus {
        status
    }

    func authorizationStatus() async -> CLAuthorizationStatus {
        status
    }

    // MARK: - Test control

    func fail(with error: Error) { self.error = error }
    func calls() -> Int { callCount }

    private let coordinate: CLLocationCoordinate2D
    private let status: CLAuthorizationStatus
    private var error: Error?
    private var callCount = 0
}
