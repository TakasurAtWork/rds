//
//  LocationDependencyContainer.swift
//  RDS
//
//  Created by Takasur Azeem on 12/7/25.
//

import Foundation
import CoreLocation

/// Location-level Dependency Container that manages location-related services
/// This container handles location tracking, geocoding, and related functionality
public class LocationDependencyContainer {
    
    // MARK: - Initialization
    
    public init() {
        // Initialize stateful components
        self.locationManager = CLLocationManager()
        self.locationTracker = LocationTracker(locationManager: self.locationManager)
    }
    
    // MARK: - Public Factory Methods
    
    /// Creates a new LocationService instance
    /// Services are ephemeral and should be created as needed
    public func makeLocationService() -> LocationService {
        MainLocationService(
            locationTracker: self.locationTracker,
            geocoder: makeGeocoder()
        )
    }
    
    /// Creates a new GeofencingService instance
    public func makeGeofencingService() -> GeofencingService {
        MainGeofencingService(
            locationManager: self.locationManager
        )
    }
    
    // MARK: - Private Factory Methods
    
    private func makeGeocoder() -> Geocoder {
        CoreLocationGeocoder()
    }
    
    // MARK: - Private Properties (Stateful Components)
    
    /// Core Location manager for system location services
    private let locationManager: CLLocationManager
    
    /// Location tracker maintains current location state
    private let locationTracker: LocationTracker
}

// MARK: - Supporting Types

/// Protocol for location services
public protocol LocationService {
    func getCurrentLocation() async throws -> CLLocationCoordinate2D
    func requestLocationPermission() async -> Bool
    func reverseGeocode(coordinate: CLLocationCoordinate2D) async throws -> String
}

/// Main implementation of LocationService
public class MainLocationService: LocationService {
    private let locationTracker: LocationTracker
    private let geocoder: Geocoder
    
    init(locationTracker: LocationTracker, geocoder: Geocoder) {
        self.locationTracker = locationTracker
        self.geocoder = geocoder
    }
    
    public func getCurrentLocation() async throws -> CLLocationCoordinate2D {
        return try await locationTracker.getCurrentLocation()
    }
    
    public func requestLocationPermission() async -> Bool {
        return await locationTracker.requestPermission()
    }
    
    public func reverseGeocode(coordinate: CLLocationCoordinate2D) async throws -> String {
        return try await geocoder.reverseGeocode(coordinate: coordinate)
    }
}

/// Protocol for geofencing services
public protocol GeofencingService {
    func startMonitoring(region: CLCircularRegion)
    func stopMonitoring(region: CLCircularRegion)
}

/// Main implementation of GeofencingService
public class MainGeofencingService: GeofencingService {
    private let locationManager: CLLocationManager
    
    init(locationManager: CLLocationManager) {
        self.locationManager = locationManager
    }
    
    public func startMonitoring(region: CLCircularRegion) {
        locationManager.startMonitoring(for: region)
    }
    
    public func stopMonitoring(region: CLCircularRegion) {
        locationManager.stopMonitoring(for: region)
    }
}

/// Location tracker manages current location state
public class LocationTracker: NSObject, CLLocationManagerDelegate {
    private let locationManager: CLLocationManager
    @Published public private(set) var currentLocation: CLLocationCoordinate2D?
    
    private var locationContinuation: CheckedContinuation<CLLocationCoordinate2D, Error>?
    private var permissionContinuation: CheckedContinuation<Bool, Never>?
    
    init(locationManager: CLLocationManager) {
        self.locationManager = locationManager
        super.init()
        self.locationManager.delegate = self
    }
    
    func getCurrentLocation() async throws -> CLLocationCoordinate2D {
        return try await withCheckedThrowingContinuation { continuation in
            self.locationContinuation = continuation
            locationManager.requestLocation()
        }
    }
    
    func requestPermission() async -> Bool {
        return await withCheckedContinuation { continuation in
            self.permissionContinuation = continuation
            locationManager.requestWhenInUseAuthorization()
        }
    }
    
    // MARK: - CLLocationManagerDelegate
    
    public func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        currentLocation = location.coordinate
        locationContinuation?.resume(returning: location.coordinate)
        locationContinuation = nil
    }
    
    public func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        locationContinuation?.resume(throwing: error)
        locationContinuation = nil
    }
    
    public func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let authorized = manager.authorizationStatus == .authorizedWhenInUse || 
                        manager.authorizationStatus == .authorizedAlways
        permissionContinuation?.resume(returning: authorized)
        permissionContinuation = nil
    }
}

/// Protocol for geocoding services
public protocol Geocoder {
    func reverseGeocode(coordinate: CLLocationCoordinate2D) async throws -> String
}

/// Core Location-based geocoder implementation
public class CoreLocationGeocoder: Geocoder {
    private let geocoder = CLGeocoder()
    
    public func reverseGeocode(coordinate: CLLocationCoordinate2D) async throws -> String {
        let location = CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)
        let placemarks = try await geocoder.reverseGeocodeLocation(location)
        
        guard let placemark = placemarks.first else {
            throw GeocodingError.noResults
        }
        
        // Format address from placemark
        var addressComponents: [String] = []
        if let name = placemark.name { addressComponents.append(name) }
        if let locality = placemark.locality { addressComponents.append(locality) }
        if let administrativeArea = placemark.administrativeArea { addressComponents.append(administrativeArea) }
        
        return addressComponents.joined(separator: ", ")
    }
}

/// Geocoding errors
public enum GeocodingError: Error {
    case noResults
}