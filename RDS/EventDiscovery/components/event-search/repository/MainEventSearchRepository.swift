import Foundation
import CoreLocation

/// Coordinates the Event Search Datastore and Service.
///
/// Stateless and ephemeral: everything it knows lives in the injected Datastore,
/// so creating one per use is correct and cheap.
struct MainEventSearchRepository: EventSearchRepository {

    init(
        datastore: any EventSearchDatastore,
        service: any EventSearchService,
        logProvider: any LoggingProvider
    ) {
        self.datastore = datastore
        self.service = service
        self.logProvider = logProvider
    }

    func getEvent(byId id: String) async throws -> Event {
        if let cached = try await cachedEvent(byId: id) {
            return cached
        }

        let event: Event
        do {
            // Coalesced: if another task is already fetching this id, this joins
            // that request instead of starting a second one.
            event = try await datastore.loadOnce(id: id) {
                try await service.getEvent(byId: id)
            }
        } catch let error as CancellationError {
            // Cancellation is the caller's own doing and must reach them intact.
            // Wrapping it would make "the user navigated away" look like a
            // service outage.
            throw error
        } catch let error as EventSearchError {
            throw error
        } catch {
            throw EventSearchError.service(inner: error)
        }

        do {
            // Keyed by the id that was asked for, not by the id that came back.
            try await datastore.save(event, for: id)
        } catch {
            // The value is in hand; failing the whole call because it could not
            // be cached would be worse than serving it. Reported, not silenced.
            await logProvider.warning(
                "event-search: fetched \(id) but could not cache it - \(String(describing: error))"
            )
        }

        return event
    }

    func findEvents(near location: CLLocationCoordinate2D) async throws -> [Event] {
        do {
            return try await service.findEvents(near: location)
        } catch let error as CancellationError {
            throw error
        } catch let error as EventSearchError {
            throw error
        } catch {
            throw EventSearchError.service(inner: error)
        }
    }

    func clearCache() async throws {
        do {
            try await datastore.flush()
        } catch {
            throw EventSearchError.datastore(inner: error)
        }
    }

    // MARK: - Private

    /// A cache read that fails is treated as a miss - but only after saying so,
    /// so a persistently unreadable store shows up in logs instead of silently
    /// turning every request into a network call.
    private func cachedEvent(byId id: String) async throws -> Event? {
        do {
            return try await datastore.get(byId: id)
        } catch {
            await logProvider.warning(
                "event-search: cache read failed for \(id), falling through to service - \(String(describing: error))"
            )
            return nil
        }
    }

    private let datastore: any EventSearchDatastore
    private let service: any EventSearchService
    private let logProvider: any LoggingProvider
}
