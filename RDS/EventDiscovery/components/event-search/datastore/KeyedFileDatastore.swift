import Foundation

/// Actor-based file datastore that persists keyed data to disk
/// Implements the KeyedDatastore protocol with file-based persistence
actor KeyedFileDatastore: KeyedDatastore {
    
    init(purpose: String) {
        self.purpose = purpose
        self.baseUrl = URL
            .applicationSupportDirectory
            .appendingPathComponent("file-datastore")
            .appendingPathComponent(purpose)
        
        // Create storage directory if it doesn't exist
        try? FileManager.default.createDirectory(
            at: self.baseUrl,
            withIntermediateDirectories: true
        )
    }
    
    func get<Key: Hashable, Value: Codable>(with key: Key) async throws -> Value? {
        let fileName = generateFileName(for: key)
        let url = baseUrl.appendingPathComponent(fileName)
        
        guard FileManager.default.fileExists(atPath: url.path) else {
            return nil
        }
        
        do {
            let data = try Data(contentsOf: url)
            return try JSONDecoder().decode(Value.self, from: data)
        } catch {
            print("Error reading from file datastore: \(error)")
            throw DatastoreError.readError(key: String(describing: key), error: error)
        }
    }
    
    func save<Key: Hashable, Value: Codable>(_ value: Value, for key: Key) async throws {
        let fileName = generateFileName(for: key)
        let url = baseUrl.appendingPathComponent(fileName)
        
        do {
            let data = try JSONEncoder().encode(value)
            try data.write(to: url, options: .atomic)
        } catch {
            print("Error saving to file datastore: \(error)")
            throw DatastoreError.writeError(key: String(describing: key), error: error)
        }
    }
    
    /// Remove a specific key from storage
    func remove<Key: Hashable>(key: Key) async throws {
        let fileName = generateFileName(for: key)
        let url = baseUrl.appendingPathComponent(fileName)
        
        guard FileManager.default.fileExists(atPath: url.path) else {
            return
        }
        
        do {
            try FileManager.default.removeItem(at: url)
        } catch {
            print("Error removing from file datastore: \(error)")
            throw DatastoreError.deleteError(key: String(describing: key), error: error)
        }
    }
    
    /// Flush all data from storage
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
            print("Error flushing file datastore: \(error)")
            throw DatastoreError.flushError(error: error)
        }
    }
    
    /// Get all keys currently stored
    func getKeys() async -> [String] {
        guard FileManager.default.fileExists(atPath: baseUrl.path) else {
            return []
        }
        
        do {
            return try FileManager.default.contentsOfDirectory(atPath: baseUrl.path)
        } catch {
            print("Error getting keys from file datastore: \(error)")
            return []
        }
    }
    
    // MARK: - Private Methods
    
    private func generateFileName<Key: Hashable>(for key: Key) -> String {
        // Convert key to a safe filename
        let keyString = String(describing: key)
        // Use hash to ensure consistent, filesystem-safe names
        return "\(abs(keyString.hashValue))-\(keyString.replacingOccurrences(of: "/", with: "_"))"
    }
    
    // MARK: - Private Properties
    
    private let purpose: String
    private let baseUrl: URL
}