import Foundation
@testable import RDS

enum EventFixture {
    static func make(
        id: String = "evt-1",
        name: String = "Test Event",
        location: String = "San Francisco",
        secondsFromReference: TimeInterval = 0,
        latitude: Double = 37.7749,
        longitude: Double = -122.4194
    ) -> Event {
        Event(
            id: id,
            name: name,
            location: location,
            date: Date(timeIntervalSinceReferenceDate: secondsFromReference),
            latitude: latitude,
            longitude: longitude
        )
    }
}
