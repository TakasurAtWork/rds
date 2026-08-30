import Testing
import Foundation
import CryptoKit
@testable import RDS

@Suite("Keyed Expiring Datastore")
struct KeyedExpiringDatastoreTests {

    @Test("A value inside its lifetime is returned")
    func freshValueIsReturned() async throws {
        let clock = MutableDateProvider(now: Date(timeIntervalSinceReferenceDate: 0))
        let store = KeyedExpiringDatastore(
            wrapping: FakeKeyedDatastore(),
            timeToLive: 60,
            dateProvider: clock
        )

        try await store.save("cached", for: "key")
        await clock.advance(by: 30)

        let value: String? = try await store.get(with: "key")
        #expect(value == "cached")
    }

    /// The guide prescribes expiry and nothing implemented it, so cached data
    /// never went stale and a server-side change was never picked up.
    @Test("A value past its lifetime reads as absent")
    func expiredValueReadsAsMiss() async throws {
        let clock = MutableDateProvider(now: Date(timeIntervalSinceReferenceDate: 0))
        let store = KeyedExpiringDatastore(
            wrapping: FakeKeyedDatastore(),
            timeToLive: 60,
            dateProvider: clock
        )

        try await store.save("cached", for: "key")
        await clock.advance(by: 61)

        let value: String? = try await store.get(with: "key")
        #expect(value == nil)
    }

    @Test("An expired record is evicted, not left on disk")
    func expiredValueIsEvicted() async throws {
        let clock = MutableDateProvider(now: Date(timeIntervalSinceReferenceDate: 0))
        let core = FakeKeyedDatastore()
        let store = KeyedExpiringDatastore(wrapping: core, timeToLive: 60, dateProvider: clock)

        try await store.save("cached", for: "key")
        await clock.advance(by: 61)
        let _: String? = try await store.get(with: "key")

        let envelope: Expiring<String>? = try await core.get(with: "key")
        #expect(envelope == nil)
    }

    @Test("An absent key is a miss, not an error")
    func absentKeyIsMiss() async throws {
        let store = KeyedExpiringDatastore(
            wrapping: FakeKeyedDatastore(),
            timeToLive: 60,
            dateProvider: MutableDateProvider(now: Date())
        )

        let value: String? = try await store.get(with: "never-written")
        #expect(value == nil)
    }
}

@Suite("Keyed Two Level Datastore")
struct KeyedTwoLevelDatastoreTests {

    @Test("A hit in the slow level is promoted into the fast one")
    func levelTwoHitIsPromoted() async throws {
        let levelOne = FakeKeyedDatastore()
        let levelTwo = FakeKeyedDatastore()
        try await levelTwo.save("value", for: "key")
        let store = KeyedTwoLevelDatastore(levelOne: levelOne, levelTwo: levelTwo)

        let value: String? = try await store.get(with: "key")

        #expect(value == "value")
        let promoted: String? = try await levelOne.get(with: "key")
        #expect(promoted == "value")
    }

    @Test("A save reaches both levels")
    func saveWritesBothLevels() async throws {
        let levelOne = FakeKeyedDatastore()
        let levelTwo = FakeKeyedDatastore()
        let store = KeyedTwoLevelDatastore(levelOne: levelOne, levelTwo: levelTwo)

        try await store.save("value", for: "key")

        let one: String? = try await levelOne.get(with: "key")
        let two: String? = try await levelTwo.get(with: "key")
        #expect(one == "value")
        #expect(two == "value")
    }

    /// A removal that cleared only L1 would be undone by the next read, which
    /// promotes the surviving L2 copy straight back up.
    @Test("A removal clears both levels")
    func removeClearsBothLevels() async throws {
        let levelOne = FakeKeyedDatastore()
        let levelTwo = FakeKeyedDatastore()
        let store = KeyedTwoLevelDatastore(levelOne: levelOne, levelTwo: levelTwo)
        try await store.save("value", for: "key")

        try await store.remove(key: "key")

        let value: String? = try await store.get(with: "key")
        #expect(value == nil)
    }

    @Test("A miss in both levels is a miss, not an error")
    func missInBothLevels() async throws {
        let store = KeyedTwoLevelDatastore(
            levelOne: FakeKeyedDatastore(),
            levelTwo: FakeKeyedDatastore()
        )

        let value: String? = try await store.get(with: "key")
        #expect(value == nil)
    }
}

@Suite("Keyed Memory Datastore")
struct KeyedMemoryDatastoreTests {

    @Test("A round trip returns the value")
    func roundTrip() async throws {
        let store = KeyedMemoryDatastore()
        try await store.save(EventFixture.make(id: "evt-1"), for: "evt-1")

        let value: Event? = try await store.get(with: "evt-1")
        #expect(value?.id == "evt-1")
    }

    /// Two components sharing one key for different payloads is a programming
    /// error. Reporting it as a miss would spin the caller into an endless
    /// fetch-and-overwrite loop instead.
    @Test("A hit of the wrong type is reported, not silently treated as a miss")
    func typeMismatchIsReported() async throws {
        let store = KeyedMemoryDatastore()
        try await store.save("a string", for: "key")

        await #expect(throws: DatastoreError.self) {
            let _: Event? = try await store.get(with: "key")
        }
    }

    @Test("Flush clears everything")
    func flushClears() async throws {
        let store = KeyedMemoryDatastore()
        try await store.save("value", for: "key")

        try await store.flush()

        let value: String? = try await store.get(with: "key")
        #expect(value == nil)
    }
}

@Suite("Keyed File Datastore", .serialized)
struct KeyedFileDatastoreTests {

    /// Regression, and the headline defect: filenames were derived from
    /// `hashValue`, which Swift seeds randomly per process. A store advertised as
    /// surviving app launches therefore had a zero percent hit rate across them,
    /// and leaked one orphan file per key per launch. Pinning the name to a
    /// content digest is what makes it stable.
    @Test("A record's filename is a stable digest of its key")
    func fileNameIsStableAcrossProcesses() async throws {
        let purpose = "test-stability"
        let store = makeStore(purpose: purpose)
        try await store.save("value", for: "my-key")

        let expected = SHA256
            .hash(data: Data("my-key".utf8))
            .map { String(format: "%02x", $0) }
            .joined()

        let names = try FileManager.default.contentsOfDirectory(atPath: directory(for: purpose).path)
        #expect(names == [expected])

        try cleanUp(purpose: purpose)
    }

    @Test("A value written by one instance is read by another")
    func valueSurvivesANewInstance() async throws {
        let purpose = "test-round-trip"
        try await makeStore(purpose: purpose).save("value", for: "key")

        let value: String? = try await makeStore(purpose: purpose).get(with: "key")
        #expect(value == "value")

        try cleanUp(purpose: purpose)
    }

    /// Regression: the guide's own sample read the file unconditionally, so the
    /// first request on a fresh install threw instead of falling through.
    @Test("An absent key is a miss, not an error")
    func absentKeyIsMiss() async throws {
        let purpose = "test-miss"
        let value: String? = try await makeStore(purpose: purpose).get(with: "never-written")
        #expect(value == nil)
        try cleanUp(purpose: purpose)
    }

    @Test("A stored value that no longer decodes is reported as incompatible")
    func undecodableValueIsReported() async throws {
        let purpose = "test-incompatible"
        let store = makeStore(purpose: purpose)
        try await store.save("a string", for: "key")

        let thrown = await #expect(throws: DatastoreError.self) {
            let _: Event? = try await store.get(with: "key")
        }
        guard case .incompatibleStoredValue = try #require(thrown) else {
            Issue.record("expected .incompatibleStoredValue, got \(String(describing: thrown))")
            return
        }

        try cleanUp(purpose: purpose)
    }

    @Test("Removal deletes the record")
    func removeDeletesRecord() async throws {
        let purpose = "test-remove"
        let store = makeStore(purpose: purpose)
        try await store.save("value", for: "key")

        try await store.remove(key: "key")

        let value: String? = try await store.get(with: "key")
        #expect(value == nil)
        try cleanUp(purpose: purpose)
    }

    @Test("Flush empties the store")
    func flushEmpties() async throws {
        let purpose = "test-flush"
        let store = makeStore(purpose: purpose)
        try await store.save("one", for: "a")
        try await store.save("two", for: "b")

        try await store.flush()

        let names = try FileManager.default.contentsOfDirectory(atPath: directory(for: purpose).path)
        #expect(names.isEmpty)
        try cleanUp(purpose: purpose)
    }

    // MARK: - Helpers

    private func makeStore(purpose: String) -> KeyedFileDatastore {
        KeyedFileDatastore(purpose: purpose, logProvider: RecordingLoggingProvider())
    }

    private func directory(for purpose: String) -> URL {
        URL.applicationSupportDirectory
            .appendingPathComponent("file-datastore")
            .appendingPathComponent(purpose)
    }

    private func cleanUp(purpose: String) throws {
        try? FileManager.default.removeItem(at: directory(for: purpose))
    }
}
