import Foundation

/// Stand-in `EventManagementService` for development, before a real backend
/// exists.
///
/// Stateless, which is what a Service must be. An earlier version of this file
/// kept a mutable `[Event]` and treated it as the record of what existed - a
/// second source of truth beside the Datastore, and one that emptied on every
/// launch. The result was a real defect: create an event, relaunch, edit it, and
/// the update failed with "not found" even though the event was on disk.
///
/// Deciding whether an event exists is the Repository's call, made against the
/// Datastore. This type only reports whether the remote accepted the write.
struct StaticEventManagementService: EventManagementService {

    init() {}

    func createEvent(_ event: Event) async throws -> Event {
        // A real service may return the event with server-assigned fields
        // populated, which is why the Repository persists what comes back rather
        // than what it sent.
        event
    }

    func updateEvent(_ event: Event) async throws -> Event {
        event
    }

    func deleteEvent(byId id: String) async throws {}

    func getAllEvents() async throws -> [Event] {
        // A fresh account has nothing stored remotely.
        []
    }
}
