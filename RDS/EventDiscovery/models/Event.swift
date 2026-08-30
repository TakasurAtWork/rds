import Foundation
import CoreLocation

/// An event, as consumers of the Event Discovery framework see it.
///
/// `Sendable` because an RDS model crosses isolation domains constantly: it is
/// returned from an actor-isolated Datastore, handed through an ephemeral
/// Repository, and consumed on the main actor by a ViewModel.
public struct Event: Codable, Identifiable, Sendable, Equatable {
    public let id: String
    public let name: String
    public let location: String
    public let date: Date
    public let latitude: Double
    public let longitude: Double

    public var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    public init(
        id: String,
        name: String,
        location: String,
        date: Date,
        latitude: Double,
        longitude: Double
    ) {
        self.id = id
        self.name = name
        self.location = location
        self.date = date
        self.latitude = latitude
        self.longitude = longitude
    }
}
