import Foundation
import CoreLocation

public struct Event: Codable, Identifiable {
    public let id: String
    let name: String
    let location: String
    let date: Date
    let latitude: Double
    let longitude: Double
    
    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
    
    public init(id: String, name: String, location: String, date: Date, latitude: Double, longitude: Double) {
        self.id = id
        self.name = name
        self.location = location
        self.date = date
        self.latitude = latitude
        self.longitude = longitude
    }
}