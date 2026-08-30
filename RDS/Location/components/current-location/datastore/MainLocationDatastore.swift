import Foundation
import CoreLocation

/// In-memory `LocationDatastore`, and the framework's `CurrentLocationProvider`.
actor MainLocationDatastore {

    init() {}

    private var coordinate: CLLocationCoordinate2D?
}

extension MainLocationDatastore: LocationDatastore {
    func lastKnownLocation() async -> CLLocationCoordinate2D? {
        coordinate
    }

    func save(_ coordinate: CLLocationCoordinate2D) async {
        self.coordinate = coordinate
    }

    func clear() async {
        coordinate = nil
    }
}
