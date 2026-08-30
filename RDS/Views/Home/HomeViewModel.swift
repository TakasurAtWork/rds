import Foundation

/// Drives the events feed.
///
/// Holds no data of its own beyond what it is told: it observes the Repository's
/// event stream, so it cannot drift out of step with any other screen showing the
/// same list. The previous version fetched a private copy in `loadEvents()` and
/// appended to it after a create, which meant the map screen kept showing the old
/// list until it happened to reload.
@Observable
@MainActor
public final class HomeViewModel {

    public init(eventManagementRepository: any EventManagementRepository) {
        self.eventManagementRepository = eventManagementRepository
    }

    public private(set) var events: [Event] = []
    public private(set) var isLoading = false
    public private(set) var errorMessage: String?

    /// Seeds the list, then follows it for as long as the caller keeps this task
    /// alive.
    func start() async {
        // Subscribe before refreshing so a change made during the refresh is
        // buffered rather than missed.
        let changes = await eventManagementRepository.observeEvents()

        await refresh()

        for await events in changes {
            self.events = events
        }
    }

    func refresh() async {
        isLoading = true
        errorMessage = nil

        do {
            events = try await eventManagementRepository.getAllEvents()
        } catch is CancellationError {
            // The screen went away. Not a failure to report.
        } catch {
            errorMessage = Self.message(for: error)
        }

        isLoading = false
    }

    func createEvent(
        name: String,
        location: String,
        date: Date,
        latitude: Double,
        longitude: Double
    ) async -> Bool {
        errorMessage = nil

        let event = Event(
            id: UUID().uuidString,
            name: name,
            location: location,
            date: date,
            latitude: latitude,
            longitude: longitude
        )

        do {
            // No local append: the Datastore broadcasts the change and the
            // observation above applies it, so there is one path by which this
            // list ever changes.
            _ = try await eventManagementRepository.createEvent(event)
            return true
        } catch is CancellationError {
            return false
        } catch {
            errorMessage = Self.message(for: error)
            return false
        }
    }

    func deleteEvent(_ event: Event) async {
        errorMessage = nil

        do {
            try await eventManagementRepository.deleteEvent(byId: event.id)
        } catch is CancellationError {
            return
        } catch {
            errorMessage = Self.message(for: error)
        }
    }

    /// Typed errors earn their keep here: each case maps to something a person
    /// can act on, instead of one `localizedDescription` for every failure.
    static func message(for error: Error) -> String {
        guard let error = error as? EventManagementError else {
            return "Something went wrong. Please try again."
        }

        switch error {
        case .eventNotFound:
            return "That event no longer exists."
        case .invalidEventData(let reason):
            return reason
        case .service:
            return "We couldn't reach the events service. Please try again."
        case .datastore:
            return "We couldn't save your events on this device."
        case .generic(let message, _):
            return message ?? "Something went wrong. Please try again."
        }
    }

    private let eventManagementRepository: any EventManagementRepository
}
