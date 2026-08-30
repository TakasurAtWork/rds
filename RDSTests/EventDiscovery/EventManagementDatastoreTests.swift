import Testing
import Foundation
@testable import RDS

@Suite("Event Management Datastore")
struct EventManagementDatastoreTests {

    /// Regression: the index used to be read, mutated and written with `await` on
    /// both sides, so two overlapping saves each read the same snapshot and one
    /// event was silently dropped.
    @Test("Concurrent saves do not lose events")
    func concurrentSavesKeepEveryEvent() async throws {
        let datastore = MainEventManagementDatastore(coreDatastore: FakeKeyedDatastore())

        await withTaskGroup(of: Void.self) { group in
            for index in 0..<50 {
                group.addTask {
                    try? await datastore.save(EventFixture.make(id: "evt-\(index)"))
                }
            }
        }

        let all = try await datastore.getAll()
        #expect(all.count == 50)
    }

    /// Regression: delete used to remove the event from the all-events list while
    /// leaving its own record behind, so `get(byId:)` resurrected it.
    @Test("A deleted event is not readable by id")
    func deleteRemovesTheRecord() async throws {
        let datastore = MainEventManagementDatastore(coreDatastore: FakeKeyedDatastore())
        try await datastore.save(EventFixture.make(id: "evt-1"))

        try await datastore.delete(byId: "evt-1")

        #expect(try await datastore.get(byId: "evt-1") == nil)
        #expect(try await datastore.getAll().isEmpty)
    }

    @Test("Deleting an absent event is not an error")
    func deleteAbsentIsNoOp() async throws {
        let datastore = MainEventManagementDatastore(coreDatastore: FakeKeyedDatastore())
        try await datastore.delete(byId: "nope")
        #expect(try await datastore.getAll().isEmpty)
    }

    /// Regression: with no way to tell "never fetched" from "genuinely empty", a
    /// user with no events re-queried the service on every single read.
    @Test("An empty store reports as populated once it has been written")
    func populatedDistinguishesEmptyFromUnfetched() async throws {
        let datastore = MainEventManagementDatastore(coreDatastore: FakeKeyedDatastore())

        #expect(try await datastore.isPopulated() == false)

        try await datastore.replaceAll([])

        #expect(try await datastore.isPopulated() == true)
        #expect(try await datastore.getAll().isEmpty)
    }

    @Test("replaceAll writes the whole set in one operation")
    func replaceAllWritesOnce() async throws {
        let core = FakeKeyedDatastore()
        let datastore = MainEventManagementDatastore(coreDatastore: core)

        try await datastore.replaceAll([
            EventFixture.make(id: "a"),
            EventFixture.make(id: "b"),
            EventFixture.make(id: "c"),
        ])

        #expect(try await datastore.getAll().count == 3)
        // One write for three events, not three.
        #expect(await core.writes() == 1)
    }

    @Test("Changes are broadcast to observers")
    func changesEmitOnMutation() async throws {
        let datastore = MainEventManagementDatastore(coreDatastore: FakeKeyedDatastore())
        let stream = await datastore.changes()

        var iterator = stream.makeAsyncIterator()
        let initial = await iterator.next()
        #expect(initial?.isEmpty == true)

        try await datastore.save(EventFixture.make(id: "evt-1"))

        let afterSave = await iterator.next()
        #expect(afterSave?.count == 1)
    }

    @Test("Events come back in a stable order")
    func getAllIsOrdered() async throws {
        let datastore = MainEventManagementDatastore(coreDatastore: FakeKeyedDatastore())
        try await datastore.save(EventFixture.make(id: "b", secondsFromReference: 200))
        try await datastore.save(EventFixture.make(id: "a", secondsFromReference: 100))

        let all = try await datastore.getAll()

        #expect(all.map(\.id) == ["a", "b"])
    }

    @Test("Concurrent first readers share one hydration read")
    func hydrationIsCoalesced() async throws {
        let core = FakeKeyedDatastore()
        let datastore = MainEventManagementDatastore(coreDatastore: core)

        await withTaskGroup(of: Void.self) { group in
            for _ in 0..<10 {
                group.addTask {
                    _ = try? await datastore.getAll()
                }
            }
        }

        #expect(await core.reads() == 1)
    }
}
