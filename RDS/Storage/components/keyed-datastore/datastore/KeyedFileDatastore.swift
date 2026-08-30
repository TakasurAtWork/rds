import Foundation
import CryptoKit

/// Durable `KeyedDatastore` backed by one JSON file per record.
///
/// Slow and cheap: a natural L2 behind `KeyedMemoryDatastore`.
actor KeyedFileDatastore: KeyedDatastore {

    init(purpose: String, logProvider: LoggingProvider) {
        self.purpose = purpose
        self.logProvider = logProvider
        self.baseUrl = URL
            .applicationSupportDirectory
            .appendingPathComponent("file-datastore")
            .appendingPathComponent(purpose)
    }

    /// Creates the storage directory, once, on first use.
    ///
    /// Deliberately not done in `init`. Doing it there meant blocking file I/O on
    /// whichever actor happened to build the Dependency Container - the main one,
    /// at launch - and because an initialiser cannot throw into an `async`
    /// caller, the failure was discarded with `try?`. A directory that could not
    /// be created then produced a write error on every later call, for a reason
    /// nobody had recorded.
    private func ensureReady() async throws {
        if let readiness {
            return try await readiness.value
        }

        let url = baseUrl
        let task = Task<Void, Error> {
            try FileManager.default.createDirectory(
                at: url,
                withIntermediateDirectories: true
            )
        }
        readiness = task

        do {
            try await task.value
        } catch {
            // Cleared so a transient cause - a locked device at background
            // launch, say - does not permanently disable the store.
            readiness = nil
            await logProvider.error("\(purpose): could not create storage directory", inner: error)
            throw DatastoreError.writeError(key: "<storage-directory>", inner: error)
        }
    }

    func get<Key: Hashable & Sendable, Value: Codable & Sendable>(
        with key: Key
    ) async throws -> Value? {
        try await ensureReady()
        let url = fileUrl(for: key)

        guard FileManager.default.fileExists(atPath: url.path) else {
            // An absent key is a miss, never an error. Throwing here would make
            // every first-launch request fail instead of falling through to the
            // Service.
            return nil
        }

        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch {
            await logProvider.error("\(purpose): failed to read record", inner: error)
            throw DatastoreError.readError(key: String(describing: key), inner: error)
        }

        do {
            return try JSONDecoder().decode(Value.self, from: data)
        } catch {
            // Bytes are present but no longer decode: a model changed without a
            // cache migration. This is deliberately NOT reported as a miss - a
            // miss would re-fetch and overwrite, hiding the incompatibility until
            // it appears somewhere less obvious.
            await logProvider.error("\(purpose): stored record no longer decodes", inner: error)
            throw DatastoreError.incompatibleStoredValue(
                key: String(describing: key),
                expected: String(describing: Value.self),
                inner: error
            )
        }
    }

    func save<Key: Hashable & Sendable, Value: Codable & Sendable>(
        _ value: Value,
        for key: Key
    ) async throws {
        try await ensureReady()
        let url = fileUrl(for: key)

        do {
            let data = try JSONEncoder().encode(value)
            try data.write(to: url, options: .atomic)
        } catch {
            await logProvider.error("\(purpose): failed to write record", inner: error)
            throw DatastoreError.writeError(key: String(describing: key), inner: error)
        }
    }

    func remove<Key: Hashable & Sendable>(key: Key) async throws {
        try await ensureReady()
        let url = fileUrl(for: key)

        guard FileManager.default.fileExists(atPath: url.path) else {
            return
        }

        do {
            try FileManager.default.removeItem(at: url)
        } catch {
            await logProvider.error("\(purpose): failed to remove record", inner: error)
            throw DatastoreError.deleteError(key: String(describing: key), inner: error)
        }
    }

    func flush() async throws {
        guard FileManager.default.fileExists(atPath: baseUrl.path) else {
            return
        }

        do {
            let contentUrls = try FileManager.default.contentsOfDirectory(
                at: baseUrl,
                includingPropertiesForKeys: nil
            )
            for url in contentUrls {
                try FileManager.default.removeItem(at: url)
            }
        } catch {
            await logProvider.error("\(purpose): failed to flush", inner: error)
            throw DatastoreError.flushError(inner: error)
        }
    }

    // MARK: - Private

    private func fileUrl<Key: Hashable & Sendable>(for key: Key) -> URL {
        baseUrl.appendingPathComponent(fileName(for: key))
    }

    /// Maps a key to a stable, filesystem-safe name.
    ///
    /// This deliberately does NOT use `hashValue`. Swift seeds `Hashable` with a
    /// per-process random value, so a `hashValue`-derived filename changes on
    /// every launch: a durable store built that way never reads back anything it
    /// wrote in an earlier session, and instead leaks one orphan file per key per
    /// launch. `abs(_:)` on a hash is a second hazard - it traps on `Int.min`.
    ///
    /// SHA-256 of the key's description is stable across launches and processes.
    private func fileName<Key: Hashable & Sendable>(for key: Key) -> String {
        let keyBytes = Data(String(describing: key).utf8)
        return SHA256
            .hash(data: keyBytes)
            .map { String(format: "%02x", $0) }
            .joined()
    }

    private let purpose: String
    private let baseUrl: URL
    private let logProvider: LoggingProvider
    private var readiness: Task<Void, Error>?
}
