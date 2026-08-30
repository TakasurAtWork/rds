import Foundation
import CoreLocation

/// Drives the events map.
///
/// Keeps the user's own events and nearby catalogue events in separate
/// properties. The previous version wrote search results into the same `events`
/// array the feed used, so a search silently replaced the user's list.
@Observable
@MainActor
public final class MapViewModel {

    public init(
        eventManagementRepository: any EventManagementRepository,
        eventSearchRepository: any EventSearchRepository,
        currentLocationProvider: any CurrentLocationProvider,
        locationRepository: any LocationRepository
    ) {
        self.eventManagementRepository = eventManagementRepository
        self.eventSearchRepository = eventSearchRepository
        self.currentLocationProvider = currentLocationProvider
        self.locationRepository = locationRepository
    }

    public private(set) var events: [Event] = []
    public private(set) var nearbyEvents: [Event] = []
    public private(set) var isLoading = false
    public private(set) var errorMessage: String?
    public var selectedEvent: Event?

    func start() async {
        let changes = await eventManagementRepository.observeEvents()

        for await events in changes {
            self.events = events
        }
    }

    /// Finds catalogue events near the user.
    ///
    /// Note the absent location parameter. `CurrentLocationProvider` supplies the
    /// coordinates, so this method has one dependency to fail rather than two,
    /// and no caller needs to know where the user is before asking.
    func findNearbyEvents() async {
        isLoading = true
        errorMessage = nil

        do {
            guard await locationRepository.requestPermission() else {
                errorMessage = "Location access is needed to find events near you."
                isLoading = false
                return
            }

            let coordinate = try await currentLocationProvider.getCurrentLocation()
            nearbyEvents = try await eventSearchRepository.findEvents(near: coordinate)
        } catch is CancellationError {
            // Screen dismissed.
        } catch {
            errorMessage = Self.message(for: error)
        }

        isLoading = false
    }

    static func message(for error: Error) -> String {
        if let error = error as? LocationError {
            switch error {
            case .permissionDenied:
                return "Location access is turned off for this app."
            case .noLastKnownLocation, .locationUnavailable:
                return "We couldn't work out where you are."
            case .service, .generic:
                return "Location is unavailable right now."
            }
        }

        if let error = error as? EventSearchError {
            switch error {
            case .notFound:
                return "That event no longer exists."
            case .missingAPIKey:
                return "Event search is not configured in this build."
            case .service:
                return "We couldn't reach the events service. Please try again."
            case .datastore:
                return "We couldn't read cached events on this device."
            case .generic(let message, _):
                return message ?? "Something went wrong. Please try again."
            }
        }

        return "Something went wrong. Please try again."
    }

    private let eventManagementRepository: any EventManagementRepository
    private let eventSearchRepository: any EventSearchRepository
    private let currentLocationProvider: any CurrentLocationProvider
    private let locationRepository: any LocationRepository
}
