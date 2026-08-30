# RDS Architecture

**Writer's Note:** This document presents a comprehensive architectural pattern for building scalable, maintainable applications using the RDS (Repository-Datastore-Service) pattern.

## Initial Terminology

- **Framework** - An independently compilable component of code that encapsulates a major area of functionality. (ex. EDS, UMS)
- **Component** - A logical group of code that provides a specific behavior. For example, where UMS is the Framework, Notifications is the Component, and consists of the RDS and Providers needed for the behaviors
- **RDS** - An architectural pattern that stands for Repository, Datastore, Service
- **Provider** - In its generic form, it is an auxiliary piece of code that offers data or behavior to a secondary consumer. In the specific form, it is an Interface that declares this behavior.
- **Dependency Container** - A Component that manages the various other Components and Providers instances and creates them for other consumers.

## Introduction

This page will be the guide for creating Frameworks that provide basic functionality, such as event discovery data and user management. It is broken into three main parts: RDS, an architectural pattern for coordinating data state; Provider, a means of offering external data; and Dependency Container, a mechanism for uniting parts and managing complexity.

Following this guide is extremely important, because having a common architecture in each component of the application allows future changes to maintain velocity by mitigating the "lost in code" effect that often happens when someone tries to get up to speed in a codebase they haven't looked at for a while. Variations in the approach to creating frameworks can be tolerated if they are supported by the needs at the time and well documented. Not following the architecture because you don't like it or don't understand it will not.

## The Layout of a Framework

Each framework will have similar layouts. This is to make it easier to navigate the code. The layouts should be appropriate for the given platform but should follow this basic format:

```
📂 EventDiscovery
├── 📁 dependency-container
├── 📂 components
│   ├── 📂 event-search
│   │   ├── 📁 exceptions
│   │   ├── 📁 service
│   │   ├── 📁 datastore
│   │   ├── 📁 repository
│   │   └── 📁 models
│   └── 📂 event-discovery
│       ├── 📁 exceptions
│       ├── 📁 service
│       ├── 📁 datastore
│       ├── 📁 repository
│       └── 📁 models
└── 📁 providers
```

- A parent folder that declares the name of the Framework
- A folder to contain the Dependency Container
- A folder for any declared Providers interfaces
- A components folder, containing one or more subfolders, one per Component. Each component folder will contain:
  - A folder for Exceptions/Errors
  - A folder for the Service interface and implementations
  - A folder for the Datastore interface and implementations
  - A folder for the Repository interface and implementations
  - A folder for the Models that the Component uses

There should be no "bare" files in any folder; everything should be contained in an appropriate folder. In other words, a folder should contain only files, or only folders, but not a mixture of both.

Two additions to that layout, both learned by getting them wrong:

- **A model shared by two Components in the same Framework belongs to the Framework, not to either Component.** Put it in a `models` folder beside `providers` and `dependency-container`. Leaving it inside whichever Component happened to define it first means the other Component reaches into its sibling's internals, which is exactly the coupling the layout exists to prevent.
- **Infrastructure used by more than one Framework is its own Framework.** A generic keyed store, for example, is not part of event search merely because event search needed it first. If a second Component imports it, hoist it - otherwise every Framework that wants a cache acquires a dependency on an unrelated domain.

## Fundamentals

The core architectural pattern used by all frameworks is called RDS, which stands for Repository, Datastore, Service. Each of these parts work together to offer some functionality that a Component will provide. The RDS pattern is founded on SOLID principles from the very beginning, and offers flexibility in development, future maintenance, and testing. Further, RDS is simple and easy to understand. Since it is compartmentalized, it allows multiple developers to work in the same component at the same time without conflict. Segregation of the logic, storage, and access of resources is a fundamental goal of Single Responsibility Principle, the 'S' in SOLID.

There are some fundamental rules that should be followed when creating any code using the RDS pattern.

### RDS Triad Component Diagram

![RDS Triad Component Diagram](rds-triad-component-diagram.png)

- Any operation in RDS should be assumed to be asynchronous. Therefore, all methods should use platform-specific asynchronous patterns. In iOS, for example, this should be with the `async` keyword.
- Because every operation is asynchronous, every part of a triad is reachable from more than one task at once. Types that cross those boundaries must be `Sendable`, and the one stateful member - the Datastore - must be an `actor` or otherwise protected. See [Concurrency](#concurrency); it is not optional detail, it is what makes the async mandate implementable.
- A Datastore reports an absent record as `nil`. A miss is never an error. `throw` is reserved for a genuine storage fault: unreadable, corrupt, or undecodable.
- The Repository should always refer to Datastores and Services via an interface (`protocol` or `interface`), which accomplishes Liskov Substitution Principle and Interface Segregation Principle.
- The Repository's Datastore and Service should be provided to it, instead of having it construct them itself. This is a fundamental principle of Dependency Inversion Principle.

In order to construct an RDS, let's look at the individual components, starting with the simplest.

## Concurrency

Declaring that every operation is asynchronous has a consequence the rest of this
guide has to answer: the parts of a triad are reached from several tasks at once.
The Datastore is the sharpest case, because it is the one member deliberately
kept alive across calls and shared by every Repository the container hands out.
An architecture that mandates `async` while saying nothing about isolation is
only half specified, and the half left out is where the data races live.

The rules below are normative.

### Everything that crosses a triad boundary is `Sendable`

Models, Repositories, Services, Datastores, Providers, and Dependency Containers.
A Repository built on one task and used from a `@MainActor` view model crosses an
isolation boundary on every call; if it is not `Sendable`, that call is a data
race the compiler will refuse to allow.

Constrain the generic parameters too. A protocol with

```swift
func save<Key: Hashable, Value: Codable>(_ value: Value, for key: Key) async throws
```

cannot be satisfied by an `actor`, because an actor-isolated implementation
cannot accept a non-`Sendable` parameter from a caller outside its isolation
domain. Since the guide's own advice is that a Datastore should be an actor, the
constraint has to be `Hashable & Sendable` and `Codable & Sendable`.

### A Datastore is an `actor`

It holds mutable state and is shared. That is the definition of the problem
actors solve. A `class` with an unsynchronised dictionary is a race whether or
not it compiles today.

### Never read-modify-write across an `await`

An `actor` serialises each method body. It does **not** serialise a sequence of
calls: every `await` is a point where another task may enter. So this loses
writes, inside an actor or not:

```swift
// WRONG. Two overlapping calls both read the same snapshot; one event is lost.
var all: [Event] = try await store.get(with: key) ?? []
all.append(event)
try await store.save(all, for: key)
```

Keep the state in the actor and make the mutation a **synchronous** step, so
nothing can interleave between the read and the write:

```swift
// The critical section contains no `await`.
private func mutate(_ change: (inout [String: Event]) -> Void) -> UInt64 {
    var current = index ?? [:]
    change(&current)
    index = current
    version &+= 1
    return version
}

// Persistence happens afterwards, and skips if a newer mutation superseded it.
private func persistIfCurrent(_ version: UInt64) async throws {
    guard version == self.version else { return }
    try await coreDatastore.save(index ?? [:], for: Self.indexKey)
}
```

The version stamp matters: without it an older snapshot's write can land after a
newer one and drop events that are still in memory. Skipping is safe only because
every write persists the whole record, so the newest write carries the older
change too.

The same trap applies to lazy loading. If the loaded value is installed in the
*calling* continuation rather than inside the shared task, waiters resume first,
apply their mutations, and are then overwritten by the snapshot that just
arrived.

### Cancellation is not a failure

`CancellationError` must be rethrown unwrapped. Every `catch` that wraps has to
let it past first:

```swift
do {
    return try await service.getEvent(byId: id)
} catch let error as CancellationError {
    throw error                                   // the caller's own decision
} catch {
    throw EventSearchError.service(inner: error)
}
```

Wrapping it reports "the user navigated away" as a service outage, which then
drives retries, alerts, and error banners for something that did not go wrong.

### Dependency Containers are `Sendable`, and may be isolated

A container is shared by construction. Hold children as `let`, constructed in
`init` - a `lazy var` on a shared container is a race in which two first callers
each run the initialiser, producing exactly the duplicate Datastores this guide
warns are catastrophic.

Factories must stay synchronous. That is satisfiable, but "synchronous" and
"callable from any isolation domain" are not the same thing: a Framework wrapping
a main-affine platform API (`CLLocationManager`, most of UIKit) will need
`@MainActor` on its container. That is an acceptable, documented deviation
provided the *products* stay unrestricted - every Repository handed out must
remain `Sendable` and callable from any task. Isolation stops at the container.

### Compile in Swift 6 language mode

None of the above is enforced in Swift 5 mode; the races simply compile. Swift 6
is what turns these rules from advice into build failures, which is the only
form of architectural rule that survives contact with a deadline.

## Service

The Service part of RDS is the mechanism that provides the functionality. Often it will facilitate communication to a web service, such as EDS or UMS, but is not limited to just consuming remote resources. It is entirely appropriate to use a Service approach for accessing an on-device source of behavior, such as device storage or sensors. In the past, a class that managed communication with a network resource was often very complex, since it had to handle the state of the network, the request, decode the response, and determine whether the response was valid or an error happened. In RDS, this is no longer the case. In most cases, the service should return fully serialized models. However, the responsibility of serialization is on the Model, not the Service. A Service in RDS does one thing, only, and that is shuttle requests from the source to the destination and handle responses from the destination to the source.

Because of the single responsibility, Services should always be stateless. There are certain cases where some behavior of one network call is predicated on the result of the previous one. As long as this does not cross the boundary of a single call to the service, this should not violate the stateless mandate. It is the responsibility of the Repository, coordinated with the Datastore, to handle state on behalf of the Service.

The Service's job is also to insulate the details behind it. For example, a REST web service that accepts data could allow modification of the data via POST, PATCH, and DELETE. The Service, however, should not expose as its API terms such as `postData` and `patchData` or have arguments like `HTTPMethod`. These are implementation details that the Service's consumers should be able to ignore.

To comply with standard practice, components of an RDS triad should be first declared using an `interface` (`protocol` in iOS). All methods should be declared with the assumption that they will be asynchronous, and so decorated with the async keyword or returning an appropriate Future/Promise. An example of a Service, written in Swift, that provides a caller with event search information can look like this:

```swift
import Foundation
import CoreLocation

public protocol EventSearchService {
    func getEvent(byId id: String) async throws -> Event
    func findEvents(near location: CLLocationCoordinate2D) async throws -> [Event]
}
```

This Service provides two functions: one to get an instance of an `Event` type for a specific event ID, and another that will return a list of `Event` instances near a given location. Each declare that they are asynchronous operations and that they could throw an exception or error.

In order to actually use our Service, we'll need an implementation. This early in development, there is no need to bother with real network code, so we will create a static `EventSearchService` that always returns the same values, which is useful for testing and initial confirmation of behaviors.

```swift
import Foundation
import CoreLocation

class StaticEventSearchService: EventSearchService {
    
    func getEvent(byId id: String) async throws -> Event {
        await Task {
            Event(id: "evt123", name: "Tech Conference 2024", location: "San Francisco", date: Date())
        }.value
    }
    
    func findEvents(near location: CLLocationCoordinate2D) async throws -> [Event] {
        await Task {
            [
                Event(id: "evt123", name: "Tech Conference 2024", location: "San Francisco", date: Date()),
                Event(id: "evt456", name: "Music Festival", location: "Oakland", date: Date())
            ]
        }.value
    }
}
```

## Datastore

The Datastore is the single source of state in an RDS triad. Its job is to serve as a cache of data across calls to the Repository, and as such can not be stateless. This means that the instance of the Datastore is typically maintained for the life of the Dependency Container that holds it. Therefore, care should be taken in the design of an RDS to ensure that memory and storage of the device is respected.

Since the Datastore will be declared as an interface like all other parts of RDS, the actual mechanism of storage can be deferred to a later time, or changed as the needs of the Package change. As long as the interface contains the appropriate API for saving and retrieving the data, any conformant classes should just work. Indeed, a composite Datastore that consists of multiple Datastores beneath it using different strategies for often-requested and lesser important, but still vital, data becomes trivial.

Because the underlying storage mechanism of state could change, making assumptions at initial design can be dangerous. A Datastore that is assumed to always be in memory, and thus have no need to be declared as asynchronous, could one day be changed to store in a cloud environment. This change would require substantial changes to both the Datastore and the Repository, which could potentially impact the consumers of the Repository, and their consumers as well. What would have been a simple swap of one class to another becomes a massive effort across multiple parts of the app.

Continuing our previous example, a datastore that is tailor made to retain `Event` instances could be built to associate the event ID to the actual `Event` instance as returned by the service. If we declare our `Event` object definition as:

```swift
import Foundation

public struct Event {
    let id: String
    let name: String
    let location: String
    let date: Date
}
```

then our datastore interface could be declared as:

```swift
public protocol EventSearchDatastore: Sendable {
    func get(byId id: String) async throws -> Event?

    /// Note the explicit id. Caching under `event.id` instead means a service
    /// that canonicalises ids, follows an alias, or returns a merged record
    /// files the answer under a key nobody asked for - so the requested id
    /// misses every single time while the cache fills with unreachable entries.
    func save(_ event: Event, for id: String) async throws

    func flush() async throws
}
```

Declaring a Datastore that manages only a single type seems rather limiting. Using generics we can create a much more useful Datastore. Further, if we are going to store models in durable storage, there needs to be some declared way that the type can be serialized and deserialized to a storable format. In the iOS world, this is most easily accomplished by using the built-in JSON conversion as provided by the `Codable` protocol. For Android, [insert some way to do that appropriate].

To improve our code, let's declare a new Datastore using generics so it can store anything that conforms to `Codable` as long as the Key conforms to `Hashable` so we can guarantee the key is unique.

```swift
extension Event: Codable, Sendable {}

public protocol KeyedDatastore: Sendable {
    func get<Key: Hashable & Sendable, Value: Codable & Sendable>(
        with key: Key
    ) async throws -> Value?

    func save<Key: Hashable & Sendable, Value: Codable & Sendable>(
        _ value: Value,
        for key: Key
    ) async throws

    /// Removing an absent key is not an error.
    func remove<Key: Hashable & Sendable>(key: Key) async throws

    /// Discards every record, so an app-level invalidation - sign-out, account
    /// switch, a model migration - can be honoured without the caller needing to
    /// know how storage works.
    func flush() async throws
}
```

An example of an implementation of this store that retains the data only in memory could easily be accomplished using a `Dictionary` with the key and values matching any types. The storage is a `Dictionary` keyed on `AnyHashable`, since the key type varies per call. Note that `[any Hashable: Any]` does not work: a `Dictionary`'s `Key` must itself conform to `Hashable`, and an existential `any Hashable` does not. `AnyHashable` is the type erasure that does. For the value, prefer `any Sendable` over `Any` so the compiler keeps checking what goes in.

```swift
actor KeyedMemoryDatastore: KeyedDatastore {
    func get<Key: Hashable & Sendable, Value: Codable & Sendable>(
        with key: Key
    ) async throws -> Value? {
        guard let stored = map[key] else { return nil }

        guard let typed = stored as? Value else {
            // A hit of the wrong type means two components are sharing a key for
            // different payloads. Returning nil would report that as a miss and
            // spin the caller into an endless fetch-and-overwrite loop.
            throw DatastoreError.incompatibleStoredValue(
                key: String(describing: key),
                expected: String(describing: Value.self),
                inner: nil
            )
        }
        return typed
    }

    func save<Key: Hashable & Sendable, Value: Codable & Sendable>(
        _ value: Value,
        for key: Key
    ) async throws {
        map[key] = value
    }

    func remove<Key: Hashable & Sendable>(key: Key) async throws {
        map[key] = nil
    }

    func flush() async throws {
        map.removeAll()
    }

    private var map: [AnyHashable: any Sendable] = [:]
}
```

We now have a couple of approaches for saving our `Event` objects. One is to have no specifically typed datastore for Events, and just use an implementation of the generic `KeyedDatastore`. For most of our uses, this will be completely appropriate. Another is to continue to use the `EventSearchDatastore` as we declared it above, but for the actual implementation, we can inject an appropriate instance of a datastore for it to use internally. This is useful when the core storage and fetching needs can be done by a generic store but some extra work on the data is needed on save and retrieve. For example, if we went with the latter approach, our implementation of the `EventSearchDatastore` would look like this:

```swift
actor MainEventSearchDatastore: EventSearchDatastore {
    init(coreDatastore: any KeyedDatastore) {
        self.coreDatastore = coreDatastore
    }

    func get(byId id: String) async throws -> Event? {
        try await coreDatastore.get(with: id)
    }

    func save(_ event: Event, for id: String) async throws {
        try await coreDatastore.save(event, for: id)
    }

    func flush() async throws {
        try await coreDatastore.flush()
    }

    private let coreDatastore: any KeyedDatastore
}
```

Then, to use the declared datastore, you would do the following. This may look rather verbose, but this is intentional. By breaking the implementations up into logical parts, modification and maintenance become easy. Managing this complexity is handled in the section on Dependency Containers.

```swift
let eventId = "evt123"
let datastore: EventSearchDatastore = MainEventSearchDatastore(coreDatastore: KeyedMemoryDatastore())
try await datastore.save(Event(id: eventId, name: "Tech Conference 2024", location: "San Francisco", date: Date()))
let saved: Event? = try await datastore.get(byId: eventId)
```

### The Datastore Contract

Because a Datastore is meant to be swappable, its conformances have to be
interchangeable in observable behaviour, not merely in signature. Four rules make
that true. Without them, replacing a memory store with a file store changes what
callers see, and the substitutability this whole design rests on is fiction.

**A miss is `nil`, not a `throw`.** An absent key is the normal case - it is what
a cold cache looks like, on every first launch. Reserve `throw` for a real storage
fault. Getting this wrong is worse than it sounds: a store that throws on a miss
makes the very first request of a fresh install fail instead of falling through to
the Service, which is the opposite of the flow described above.

**Key identity is the key's stable string form.** Never `hashValue`. Swift seeds
`Hashable` with a per-process random value, so a filename or record id derived
from `hashValue` changes on every launch. A durable store built that way has a
zero percent hit rate across launches and leaks one orphan record per key per
launch - while looking, from the outside, exactly like a cache that is merely
cold. Use a stable digest of the key's description.

**The cache key is the key that was requested**, never a field read back off the
returned value. A backend that canonicalises ids, follows an alias, or returns a
merged record hands back an object whose id differs from the one asked for; keying
on it files the answer where nobody will look, so the requested key misses forever
while the store fills with unreachable entries.

**A hit of the wrong type is reported, not silently treated as a miss.** Two
components sharing a key for different payloads is a programming error. Returning
`nil` turns it into an endless fetch-and-overwrite loop. The same holds for a
stored record that no longer decodes because a model shipped without a cache
migration: say so, and let the layer above decide.

### Expiry

Freshness is the Datastore's job, and the mechanism is deliberately invisible to
everything above it: **an expired record reads as absent**, so the Repository's
ordinary miss path refreshes it with no expiry logic of its own, and callers cannot
tell a stale entry from a cold one.

Make it a composable wrapper rather than a property of one store, and inject the
clock so a test can move time instead of sleeping:

```swift
public struct Expiring<Value: Codable & Sendable>: Codable, Sendable {
    public let value: Value
    public let expiresAt: Date?          // nil means "never expires"
}

struct KeyedExpiringDatastore: KeyedDatastore {
    func get<Key: Hashable & Sendable, Value: Codable & Sendable>(
        with key: Key
    ) async throws -> Value? {
        let envelope: Expiring<Value>? = try await wrapped.get(with: key)
        guard let envelope else { return nil }

        guard !envelope.isExpired(asOf: await dateProvider.now()) else {
            try await wrapped.remove(key: key)   // reclaim it now
            return nil
        }
        return envelope.value
    }

    private let wrapped: any KeyedDatastore
    private let timeToLive: TimeInterval
    private let dateProvider: any DateProvider
}
```

A store with no expiry is permanently stale for every key it has ever seen: an
event whose venue changes on the server is never re-fetched, and a `getAll` that
treats "the cache is non-empty" as "nothing more to do" never contacts the Service
again for the life of the install.

### Cache Lifecycle

Expiry handles data going out of date. It does not handle data that has to stop
existing. So the contract also includes `remove` and `flush`, and the Repository
above is responsible for calling them:

- **Sign-out and account switch.** Cached records belong to whoever was signed in
  when they were written. Leaving them means the next user of the device reads the
  previous user's data - a privacy failure, not a staleness bug.
- **A model change that invalidates stored records.** If a persisted type gains a
  required field, every stored copy stops decoding. Flush on version change rather
  than discovering it one undecodable record at a time.
- **Server-driven invalidation**, where the backend can say "what you have is
  wrong".

A Datastore with no way to delete is not merely incomplete. A delete implemented
as "remove it from the index" while the individual record survives produces an
event that `getAll` omits and `get(byId:)` still returns - which reads, in a bug
report, as a caching mystery.

### Two-Level Datastores

One of the advantages of the Datastore approach relying on the DIP is the ability to make fundamental changes to how data is retained without directly impacting the code above. For example, creating a Datastore that provides an L1/L2 cache approach, where the L1 is fast but expensive and L2 is slow but cheap, can easily be created using existing Datastore approaches. All that would be needed is to create separate implementations of the `KeyedDatastore`, one that uses memory and the other using file, tied together with an implementation of a datastore that knows how to coordinate between them.

We already have a "Fast and Expensive" implementation in the form of the `KeyedMemoryDatastore`. A "Slow and Cheap" implementation based around a file-based datastore could be as below:

```swift
actor KeyedFileDatastore: KeyedDatastore {

    init(rootFolder: String) {
        self.rootFolder = rootFolder
        self.baseUrl = URL
            .applicationSupportDirectory
            .appendingPathComponent(rootFolder)
    }

    func get<Key: Hashable & Sendable, Value: Codable & Sendable>(
        with key: Key
    ) async throws -> Value? {
        try await ensureReady()
        let url = baseUrl.appendingPathComponent(fileName(for: key))

        // An absent key is a miss, never an error. Reading unconditionally makes
        // every request on a fresh install throw instead of falling through to
        // the Service - which is the opposite of the flow this guide calls
        // canonical.
        guard FileManager.default.fileExists(atPath: url.path) else {
            return nil
        }

        do {
            return try JSONDecoder().decode(Value.self, from: try Data(contentsOf: url))
        } catch {
            // Bytes present but undecodable is a model change shipped without a
            // cache migration. Reporting it as a miss would overwrite the
            // evidence and hide the incompatibility.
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
        let url = baseUrl.appendingPathComponent(fileName(for: key))

        do {
            try JSONEncoder().encode(value).write(to: url, options: .atomic)
        } catch {
            throw DatastoreError.writeError(key: String(describing: key), inner: error)
        }
    }

    func remove<Key: Hashable & Sendable>(key: Key) async throws {
        try await ensureReady()
        let url = baseUrl.appendingPathComponent(fileName(for: key))
        guard FileManager.default.fileExists(atPath: url.path) else { return }
        try FileManager.default.removeItem(at: url)
    }

    func flush() async throws {
        guard FileManager.default.fileExists(atPath: baseUrl.path) else { return }
        for url in try FileManager.default.contentsOfDirectory(at: baseUrl, includingPropertiesForKeys: nil) {
            try FileManager.default.removeItem(at: url)
        }
    }

    /// Maps a key to a stable, filesystem-safe name.
    ///
    /// Deliberately NOT `hashValue`. Swift seeds `Hashable` with a per-process
    /// random value, so a `hashValue`-derived filename changes on every launch: a
    /// durable store built that way never reads back anything it wrote in an
    /// earlier session, and leaks one orphan file per key per launch instead.
    /// `abs(_:)` on a hash is a second hazard - it traps on `Int.min`.
    private func fileName<Key: Hashable & Sendable>(for key: Key) -> String {
        SHA256
            .hash(data: Data(String(describing: key).utf8))
            .map { String(format: "%02x", $0) }
            .joined()
    }

    /// Directory setup belongs here, not in `init`: an initialiser cannot throw
    /// into an async caller, so doing it there forces `try?` and discards the
    /// reason the store is unusable - and performs blocking I/O on whichever
    /// actor built the container, which is the main one at launch.
    private func ensureReady() async throws {
        if let readiness { return try await readiness.value }
        let url = baseUrl
        let task = Task<Void, Error> {
            try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        }
        readiness = task
        do {
            try await task.value
        } catch {
            readiness = nil
            throw DatastoreError.writeError(key: "<storage-directory>", inner: error)
        }
    }

    private let rootFolder: String
    private let baseUrl: URL
    private var readiness: Task<Void, Error>?
}
```

Once this is complete, a two-level datastore implementation would look something like below. As you can see, it is implemented using two Datastores, and as long as each of them conform to the `KeyedDatastore` interface it doesn't matter about the actual implementation. We can implement the class following the sequence diagram above like this:

```mermaid
sequenceDiagram
    participant CC as Consuming<br/>Component
    participant TLD as Two Level<br/>Datastore
    participant L1 as Level One<br/>Datastore
    participant L2 as Level Two<br/>Datastore
    
    CC->>TLD: get(key)
    TLD->>L1: get(key)
    alt Found in L1
        L1-->>TLD: return value
        TLD-->>CC: return value
    else Not in L1
        L1-->>TLD: return nil
        TLD->>L2: get(key)
        alt Found in L2
            L2-->>TLD: return value
            TLD->>L1: save(value, key)
            L1-->>TLD: saved
            TLD-->>CC: return value
        else Not in L2
            L2-->>TLD: return nil
            TLD-->>CC: return nil
        end
    end
    
    CC->>TLD: save(value, key)
    TLD->>L1: save(value, key)
    L1-->>TLD: saved
    TLD->>L2: save(value, key)
    L2-->>TLD: saved
    TLD-->>CC: saved
```

```swift
struct KeyedTwoLevelDatastore: KeyedDatastore {

    init(levelOne: any KeyedDatastore, levelTwo: any KeyedDatastore) {
        self.levelOne = levelOne
        self.levelTwo = levelTwo
    }

    func get<Key: Hashable & Sendable, Value: Codable & Sendable>(
        with key: Key
    ) async throws -> Value? {
        if let hit: Value = try await levelOne.get(with: key) {
            return hit
        }
        guard let hit: Value = try await levelTwo.get(with: key) else {
            return nil
        }
        try await levelOne.save(hit, for: key)
        return hit
    }

    func save<Key: Hashable & Sendable, Value: Codable & Sendable>(
        _ value: Value,
        for key: Key
    ) async throws {
        try await levelOne.save(value, for: key)
        try await levelTwo.save(value, for: key)
    }

    func remove<Key: Hashable & Sendable>(key: Key) async throws {
        // Both levels, even if the first throws. Clearing only L1 leaves a copy
        // in L2 that the next read promotes straight back up.
        do {
            try await levelOne.remove(key: key)
        } catch {
            try await levelTwo.remove(key: key)
            throw error
        }
        try await levelTwo.remove(key: key)
    }

    func flush() async throws {
        do {
            try await levelOne.flush()
        } catch {
            try await levelTwo.flush()
            throw error
        }
        try await levelTwo.flush()
    }

    private let levelOne: any KeyedDatastore
    private let levelTwo: any KeyedDatastore
}
```

Once this is complete, it is trivial to now swap out the core datastore that is backing the `EventSearchDatastore` by simply switching the implementing class from a memory-based datastore to a two level datastore, using a memory datastore as the level one cache and a filesystem datastore as the level two cache.

```swift
let eventId = "evt123"
let datastore: EventSearchDatastore = MainEventSearchDatastore(
    coreDatastore: KeyedTwoLevelDatastore(
        l1: KeyedMemoryDatastore(),
        l2: KeyedFileDatastore(rootFolder: "events")
    )
)
try await datastore.save(Event(id: eventId, name: "Tech Conference 2024", location: "San Francisco", date: Date()))
let saved: Event? = try await datastore.get(byId: eventId)
```
## Repository

The final part of the RDS triad is the Repository, which provides the core logic. It coordinates the requests and manages the fetching, caching, manipulation, and returning of data requested. Like the Service, the Repository should be stateless and ephemeral, deferring any state needs to the Datastore. In some cases the signature of the Repository and the Service will be identical. Even though they share signatures initially, it is important that the pattern of creating separate interfaces be followed, because there is no guarantee that this will always be the case.

Concrete implementations of Repository types should accept in their constructor instances of their Datastore and Service, and should be referenced in the Repository via their interfaces. This allows changes to the implementations of the Datastore and Service to minimally impact the Repository. It further aids in testing by allowing mock instances of those dependencies to be passed in.

In a standard use case where the Repository facilitates access to a network resource and caches responses to reduce repeat calls to the remote server, the flow of operation is very straightforward.

- The consuming component requests the Repository for data
- The Repository asks the Datastore if the data is available
- If the Datastore has the data, it returns it and operation completes
- If not, the data is requested from the server.
- If the data is found on the server, it is saved in the Datastore for the next time, and then returned
- If the data is not on the server, some indication is returned instead (`throw` or `null` response).

Here we have a simplified view of an RDS in a "Request" action where the Datastore is considered the "Source of Truth". In other words, the data that is in the Datastore is considered the valid data unless it does not exist, and fetches from the server only happen when it is missing. The opposite approach, where the Service is assumed to have the "Source of Truth", would have the data fetched from the Datastore only when the service was unable to provide this data. Obviously this doesn't take into account the cases where data could have an age limit. Determining whether the data is valid based on whatever rules the business case makes is part of the architectural process, and would be reflected in the dynamic diagrams such as the Sequence or State. Deciding where to put this logic is also an architectural decision. This logic could be built into the Datastore since the datastore is supposed to know what data it has.

```mermaid
graph LR
    %% The starting interface circle
    Start(( )) --- Repo[Event<br>Search<br>Repository]

    %% The connections to the other components
    %% Using --o to simulate the interface 'ball' connection
    Repo --o DS[Event<br>Search<br>Datastore]
    Repo --o Serv[Event<br>Search<br>Service]
```

Alternatively, it could be handled by the Repository, especially when there is more complex business rules around it.

To continue our previous example, a simple `EventSearchRepository` could be created as shown below. First, we create our interface to declare the operations our Repository provides. In this case, you can see that the Repository and Service both have identical signatures, but again, resist the urge to use a common interface for both.

```swift
import Foundation
import CoreLocation

public protocol EventSearchRepository {
    func getEvent(byId id: String) async throws -> Event
    func findEvents(near location: CLLocationCoordinate2D) async throws -> [Event]
}
```

A concrete implementation of the `EventSearchRepository` would use our `EventSearchDatastore` and `EventSearchService` interfaces to provide the actual functionality. Since the `getEvent` method caches the response, its behavior flows exactly as described above. Based on product decisions, it was decided that there is no need to cache the responses from the `findEvents` method, so it is simply a "passthrough" to the Service's method.

```swift
import Foundation
import CoreLocation

struct MainEventSearchRepository: EventSearchRepository {
    init(
        datastore: any EventSearchDatastore,
        service: any EventSearchService
    ) {
        self.datastore = datastore
        self.service = service
    }

    func getEvent(byId id: String) async throws -> Event {
        if let event = try await datastore.get(byId: id) {
            return event
        }

        let event = try await service.getEvent(byId: id)

        // Keyed by the id that was requested, not by the id that came back.
        try await datastore.save(event, for: id)
        return event
    }

    func findEvents(near location: CLLocationCoordinate2D) async throws -> [Event] {
        try await service.findEvents(near: location)
    }

    private let datastore: any EventSearchDatastore
    private let service: any EventSearchService
}
```

Since we declared the implementation of `EventSearchRepository` with injectable lookup and cache, it becomes trivial to test the logic inside it. We can provide our own test versions of `EventSearchDatastore` and `EventSearchService` to the Repository to return any data we like, such as a Service that always returns the same value, a Service that always fails, or a Service that returns corrupted or invalid data. In addition, using Diagnostics, different Service and Datastore implementations can be swapped around to enhance testing.

### Coalescing Concurrent Requests

A Repository is stateless and ephemeral, so on a cold cache N simultaneous callers
each miss, each call the Service, and each write the same value back. Two screens
loading at launch is enough to reproduce it.

The fix cannot live in the Repository - in-flight requests are state, and a
Repository is forbidden from holding any. It belongs to the Datastore, the
component that owns state by design. Keep the *policy* in the Repository by having
it supply the work; the Datastore guarantees only that the work runs once.

```swift
// In the Datastore protocol.
func loadOnce(
    id: String,
    using load: @escaping @Sendable () async throws -> Event
) async throws -> Event

// In the actor's implementation.
func loadOnce(
    id: String,
    using load: @escaping @Sendable () async throws -> Event
) async throws -> Event {
    if let existing = inFlight[id] {
        return try await existing.value          // join the request in progress
    }
    let task = Task { try await load() }
    inFlight[id] = task
    defer { inFlight[id] = nil }                 // cleared on success and failure
    return try await task.value
}

// At the call site, the Repository still decides what loading means.
let event = try await datastore.loadOnce(id: id) {
    try await service.getEvent(byId: id)
}
```

Clearing the entry on failure as well as success matters: otherwise one failed
fetch pins a poisoned task in the map and every later caller for that key receives
the original error forever.

## Provider

A Provider is simply an interface that declares that it is the source of some behavior. Its main purpose is to serve as a communication channel between different parts of the app that need it, but not force them to become tightly coupled. Since they are declared as interfaces, components that are in one logical area of the app can be served with information by parts in other logical locations without them having declared dependencies on each other. This eliminates the need for things such as Singletons or Event Busses, which are traditional ways of making centralized "repositories" of behavior and data accessible to more remote code.

A Provider can behave in many ways, depending on the case needed. For example, if one of the Service components in a Package needs to communicate with a remote REST service, an API key is often needed. Several approaches for getting the Service this API key is possible:

- save it as a hard-coded value in the Service implementation (worst)
- have the value contained in some resource file in the Package (not the best)
- have the Application provide the API key in some fashion (better)
- have the Service declare that it needs something to give it an API key, but leave the implementation of that to the user of the Package (best).

In the above case, our Event Search package declares that it needs something that can give it the API key for requesting data. It doesn't care what that is, just as long as it conforms to the declared interface. Because of this, the developers of the Event Search package don't have to worry about where the information will come from, leaving them able to focus on the specifics of the package behavior.

```swift
import Foundation

public protocol EventSearchAPIKeyProvider {
    func getEventSearchAPIKey() async -> String
}
```

Another example of a Provider could be a `LoggingProvider` that can define the behavior that some logging class should implement and then be passed into RDS components. Then, in the application a logging library could be written that decides appropriate log destinations. As long as that library conforms to the `LoggingProvider` interface, it could be passed to any RDS that declares it can use it. This means that the app can control log destinations, the RDS components can write to logs as it sees fit, and the two concrete implementations are not coupled in any way. Instead of one package needing to import another package that contains logging functionality, all the first package need do is declare that it wants some object that conforms to a given Provider interface, and that can be injected from any source.

Another example could be common functionality that, to enhance testability, should be easily mocked. A `NetworkProvider` and concrete implementation will been provided by a foundational package. This Provider distills the core behavior needed for network communication. By passing in an instance of this Provider to a Service, networking calls can be standardized across ALL Services. Enhancements to this Provider then gives all Services the benefits of the new functionality. Finally, testing the concrete implementations of Service components becomes trivial since a mock instance of the `NetworkProvider` can be given to the Service at test time.

### An Example

To illustrate how Providers would work to eliminate tight coupling, imagine that we need to create a Repository that facilitates fetching event discovery data. Our application is built to show events near the user's "current location", where the current location is defined by business rules. All data calls in our REST event service require location coordinates. We could have a parameter for the location at the request method of our repository. This means that every time we call for data, we would have to know the "current location".

```swift
import Foundation
import CoreLocation

protocol EventDiscoveryRepository {
    func getEvents(near location: CLLocationCoordinate2D) async throws -> [Event]
}
```

Consumers of this Repository would then be required to have not one dependency, the `EventDiscoveryRepository` but would also have to have something else that would provide them with the current location, doubling the "load" on the logic that this consumer needs. The logic flow below demonstrates this clearly.

```mermaid
sequenceDiagram
    participant Consumer
    participant LocationMgr as Location<br/>Manager
    participant EventRepo as Event<br/>Repository
    
    Consumer->>LocationMgr: get current location
    alt Location available
        LocationMgr-->>Consumer: return location
        Consumer->>EventRepo: getEvents(location)
        EventRepo-->>Consumer: return events
    else Location error
        LocationMgr-->>Consumer: throw error
        Consumer->>Consumer: handle error
    end
```

In addition to the consuming component having two dependencies, it also will need to handle two different exceptional states, one being thrown by the location management component and another being thrown by the `EventDiscoveryRepository`. The logic is also more complex, requiring possible early exits from the component if the current location is not available for some reason.

Instead, if we had a Provider that gave callers the current location that the user is viewing, it would mean that calls to get event data becomes merely "Give me events" or "Give me nearby events"; The Repository's Datastore and Service layers would be able to manage the request and ensure that if the data was already cached, that data is returned, and if not, the Service can get the appropriate data for the correct location.

If we assume that we have a different component to manage the user's "current location", its implementation could be declared to adopt the interface (conform to the protocol) and be passed in as a dependency to our Event Discovery repository instance. Now, these two components are working together, but are not tightly coupled.

```swift
import Foundation
import CoreLocation

protocol CurrentLocationProvider {
    func getCurrentLocation() async throws -> CLLocationCoordinate2D
}
```

```swift
protocol EventDiscoveryRepository {
    func getEvents() async throws -> [Event]
}
```

```swift
class MainEventDiscoveryRepository: EventDiscoveryRepository {
    init(
        service: EventDiscoveryService,
        locationProvider: CurrentLocationProvider
    ) {
        self.service = service
        self.locationProvider = locationProvider
    }
    
    func getEvents() async throws -> [Event] {
        let location = try await locationProvider.getCurrentLocation()
        return try await service.getEvents(near: location)
    }
    
    private let service: EventDiscoveryService
    private let locationProvider: CurrentLocationProvider
}
```

```mermaid
sequenceDiagram
    participant Consumer
    participant EventRepo as Event<br/>Repository
    participant LocationProv as Location<br/>Provider
    participant EventSvc as Event<br/>Service
    
    Consumer->>EventRepo: getEvents()
    EventRepo->>LocationProv: getCurrentLocation()
    LocationProv-->>EventRepo: return location
    EventRepo->>EventSvc: getEvents(location)
    EventSvc-->>EventRepo: return events
    EventRepo-->>Consumer: return events
```

At this point, the consumer of event data cares only about one thing: getting event data. Everything else, such as locations, host names, api keys, and logging, have been completely abstracted away but are still completely controllable by the application, which is exactly what we want.

This does, however, open up a potential problem. Because we have now moved the request of all data needed to accomplish a lookup of event data, there are multiple places were these calls can fail. Callers could get unexpected errors that they will not be prepared to handle. Making this manageable is the subject of the next section.

## Error Handling

Any system with multiple "moving parts" has many points of failure. Often finding where these happen is a major undertaking on their own. There are many strategies for isolating faults, from simple and amateur "log everything and sort it later" to sophisticated state management systems that immediately catch when a state transition is illegal. Striking a balance between robust error handling and writing hundreds of lines of boilerplate error checking is hard. The best approach here is one that is well-documented and consistently applied throughout an application.

In iOS 8.0, Apple introduced structured error handling with the addition of the try/catch keywords, much like most modern languages. With this, error types can be well-defined and explicitly typed. This makes declaring and identifying specific faults easier. Further, it enables errors to be handled remotely from where they occured but still have enough information associated with them to be actionable.

Where Kotlin has the ability to declare exactly what exceptions a method could throw, Swift does not. To ensure that exceptions (from here on referred only as "errors") are handled in a clear way, a hierarchy of error types is needed. The easiest way to accomplish this is to declare an error type per component. Then, this error can be subdivided into sub-errors that are specific to the failure reason. These sub-errors should have properties that adds explicit details to why the error was thrown.

### Error Hierarchies

In order to handle an error thrown deep inside an API at the most appropriate point, enough information must be placed in the error at the site of the fault. In addition, as the error is thrown up the call stack, the information needs to be retained, but not to the point where an unexpected error type is presented to a caller. To accomplish this, as errors are rethrown, they should be wrapped with an error that is specific to the current domain.

Since any well-formed architecture will have a series of dependencies injected into components, failures can come from a variety of sources. A component that manages product search could look very simple on the surface but have numerous ways it can fail. If this component was built in the standard RDS pattern, errors could be thrown from the Datastore or the Service. Since we can't make guarantees on how the Datastore will store data, errors could be as varied as a failure to write to a filesystem to an authentication error when fetching from a cloud storage site. If we simply rethrow any error we receive, error handling code at the Repository level could be presented with an error it isn't expecting and have no idea how to handle. This means that either the error goes unhandled until it reaches the top of the call stack resulting in an application abort, or it is handled as a generic "just log it and continue" problem, leading to more subtle errors being introduced into the app.

To fix this, errors that are thrown should be prepared to carry with them extra information. At the very least, the thrown error caught should be included in the new error that is rethrown. This can be accomplished with the concept of an "inner error". This way, errors thrown create a "chain of failure" as they are rethrown, and remote error handling sites can probe the error object for this information. As the error object is unwrapped, like an onion, more and more explicit error conditions are revealed. This way, detailed error reasons can be retained while keeping the error types that are thrown limited and easy to handle by the caller.

Continuing our example of Product Searching and Catalog Data, we could create an error explicitly for the Product Search RDS system. During development we identify two major points of failure: an error returned from the Product Search Service, and to be safe a "generic" error that we can add extra details if something truly unexpected happens. To each error we add appropriate details for the problem, and an optional "inner error" type.

```swift
import Foundation

enum ProductSearchError: Error {
    case generic(
        message: String? = nil,
        inner: Error? = nil
    )
    
    case service(
        inner: Error? = nil
    )
    
    case datastore(
        product: Product? = nil,
        inner: Error? = nil
    )
}
```

We can now update our Product Search Repository to throw our `ProductSearchError`, or catch any errors and wrap them in the same.

```swift
import Foundation

class MainProductSearchRepository: ProductSearchRepository {
    init(
        datastore: ProductSearchDatastore,
        service: ProductSearchService
    ) {
        self.datastore = datastore
        self.service = service
    }
    
    func getProduct(byId id: String) async throws -> Product {
        // If we fail to get from the datastore, just assume it was empty
        if let product = try? await datastore.get(byId: id) {
            return product
        }
        
        let product: Product
        do {
            product = try await service.getProduct(byId: id)
        } catch {
            throw ProductSearchError.service(inner: error)
        }
        
        do {
            try await datastore.save(product)
        } catch {
            throw ProductSearchError.datastore(product: product, inner: error)
        }
        
        return product
    }
    
    func findProducts(matching query: String) async throws -> [Product] {
        do {
            return try await service.findProducts(matching: query)
        } catch {
            throw ProductSearchError.service(inner: error)
        }
    }
    
    private let datastore: ProductSearchDatastore
    private let service: ProductSearchService
}
```

Here, you can see that there is no way that the Product Search Repository instance can throw any errors that are not `ProductSearchError`s. Plus, the callers of these methods can get the specific reason for the failure, if they care, or just handle the issue as needed. For example, in the do/catch block for saving a fetched product back into the datastore, the error returns the `Product` it tried to save along with the reason for the error. If the caller is ok with the fact that the value was returned from the server successfully, but failed to save in the datastore, they could just simply use the Product returned in the error. This approach is somewhat flakey and would require extensive documentation to make the callers aware that this could happen. A better approach might be to simply log the failure of the datastore writes as warnings and continue with the flow, though this risks these warnings being missed (or just ignored) leading to a fault hanging around longer than it should. Like all approaches to error handling, there are pros and cons.

### Let the Compiler Enforce the Hierarchy

The guarantee above - that a component only ever throws its own error type - holds
only for as long as every author remembers to wrap every throw site, with nothing
checking. Swift can check it now. Typed throws turn the convention into a
compile-time requirement:

```swift
public protocol EventSearchRepository: Sendable {
    func getEvent(byId id: String) async throws(EventSearchError) -> Event
}
```

The remark earlier in this chapter that Swift, unlike Kotlin, cannot declare which
errors a method throws no longer holds. Prefer typed throws on Repository
protocols, where the entire point is a small, closed set of failures a caller can
reason about.

Two rules go with it.

**`CancellationError` passes through unwrapped.** It is not a fault in any layer;
see the Concurrency chapter.

**A swallowed error must still be reported.** Treating a failed cache read as a
miss is legitimate and often correct - the value is still obtainable from the
Service. Doing it *silently* is not, because a store that fails every read then
looks like a store that is merely always cold, and the app quietly makes a network
call for every single request.

```swift
private func cachedEvent(byId id: String) async -> Event? {
    do {
        return try await datastore.get(byId: id)
    } catch {
        await logProvider.warning("cache read failed for \(id), falling through - \(error)")
        return nil
    }
}
```

The same applies to `try?` on a write, and to any `catch` that returns an empty
array. An empty result that a user reads as "you have nothing" must never be how a
decode failure presents itself.

## Dependency Containers

At this point it should be clear that in this architecture there are many moving parts. Any system that relies on Inversion of Control will, by design, have numerous dependencies that must be provided whenever an instance of a component is needed. Having to provide multiple dependencies every time a Repository is needed puts a tremendous burden on the consumers of a package. This can lead to shortcuts that violate fundamental rules for a Clean Architecture and make the entire system more brittle and harder to maintain.

The solution to this problem is to have a centralized mechanism that knows where all the dependencies it manages are. Further it should have some means of creating these dependencies and controlling their lifetimes. This way, when a component is needed, a consuming object can request an instance and this central depository can create it and inject all of the dependencies into it. This is the role of a Dependency Container.

Dependency Containers should be long lived and created as early in the app start-up process as appropriate. Its tasks are to be a

- factory for Repositories, Services, and Providers
- maintainer of instances of objects that need to retain state(i.e. Datastores)
- manager of the complexity of getting instances of Repositories with many Providers.

Typically there will be a single Dependency Container (DC) per package. The DC is named `PackageDependencyContainer` and will have one or more `makeComponent` factory methods. Since the consuming component is only interested in the Repositories, they will be `public`. All others should be `private`. Finally, all factory methods must NOT be asynchronous. In many cases, a Repository will be needed in a place where calling an async method will not be possible.

Synchronous is not the same as unisolated. A Framework wrapping a main-affine
platform API needs `@MainActor` on its container, which is fine as long as
everything it hands out stays `Sendable` and callable from any task - the
isolation has to stop at the container. What a synchronous factory does mean is
that **nothing in a Datastore's initialiser may do work that can fail.** An
initialiser cannot throw into an async caller, so I/O there gets written as `try?`
and the reason the store is unusable is thrown away. Move setup into an
idempotent, lazily awaited step on the actor and report its failure properly.

Let's go back to our previous examples, where we now have two different Repositories: `EventDiscoveryRepository`, and `EventSearchRepository`. At some particular point, the user needs to get event data for the current location. They also want to ensure that log messages go to our off-site logging service. To create an instance of the `EventDiscoveryRepository` would mean that it must pass in numerous parameters. This is a very cumbersome ask for the users of the package. Our simple example above, in reality, requires many more Providers, such as an `ApiKeyProvider`, a `RadiusProvider`, and a `HostnameProvider`. Merely asking for an `EventDiscoveryRepository` would result in five (or more?) parameters.

This would require you to know where to find all of these Providers at every point where a Repository was needed. Obviously this is not ideal. The Dependency Container tames this and creates a much more ergonomic approach to generating providers.

Instead of passing in Providers when getting a Repository, we pass in external Providers at construction of the Dependency Container, or create them internally. The DC then keeps track of all of the dependencies that it knows about. It keeps one instance of any Datastores that must be persistent, and as a Repository is asked for it will use these members to give the caller one.

Ideally, the request for a Repository should have zero parameters. Obviously this is not always the case but is the goal. Keep in mind that since Repositories and Services lack state, they are supposed to be "ephermeral"; Asking for one and then discarding it when finished should be the norm. If you make it too cumbersome to make a Repository, you will tempt the user into retaining the instance they created, and thus break the pattern.

```swift
import Foundation

final class EventDiscoveryDependencyContainer: Sendable {
    init(
        hostProvider: HostProvider,
        eventDiscoveryAPIKeyProvider: EventDiscoveryAPIKeyProvider,
        eventSearchAPIKeyProvider: EventSearchAPIKeyProvider,
        currentLocationProvider: CurrentLocationProvider
    ) {
        self.hostProvider = hostProvider
        self.eventDiscoveryAPIKeyProvider = eventDiscoveryAPIKeyProvider
        self.eventSearchAPIKeyProvider = eventSearchAPIKeyProvider
        self.currentLocationProvider = currentLocationProvider

        self.eventDiscoveryDatastore = MainEventDiscoveryDatastore(
            coreDatastore: KeyedMemoryDatastore()
        )
        self.eventSearchDatastore = MainEventSearchDatastore(
            coreDatastore: KeyedMemoryDatastore()
        )
    }

    func makeEventSearchRepository() -> any EventSearchRepository {
        MainEventSearchRepository(
            datastore: self.eventSearchDatastore,
            service: makeEventSearchService()
        )
    }

    func makeEventDiscoveryRepository() -> any EventDiscoveryRepository {
        MainEventDiscoveryRepository(
            service: makeEventDiscoveryService(),
            locationProvider: currentLocationProvider
        )
    }

    private func makeEventSearchService() -> any EventSearchService {
        MainEventSearchService(
            hostProvider: hostProvider,
            apiKeyProvider: eventSearchAPIKeyProvider
        )
    }

    private func makeEventDiscoveryService() -> any EventDiscoveryService {
        MainEventDiscoveryService(
            hostProvider: hostProvider,
            apiKeyProvider: eventDiscoveryAPIKeyProvider,
            currentLocationProvider: currentLocationProvider
        )
    }

    private let hostProvider: HostProvider
    private let eventDiscoveryAPIKeyProvider: EventDiscoveryAPIKeyProvider
    private let eventSearchAPIKeyProvider: EventSearchAPIKeyProvider
    private let currentLocationProvider: CurrentLocationProvider
    private let eventSearchDatastore: any EventSearchDatastore
    private let eventDiscoveryDatastore: any EventDiscoveryDatastore
}
```

Here is a typical Dependency Container. As you can see, the external dependencies needed by the components of the Package are passed via the constructor of the DC. Non-ephemeral objects are also preconstructed at this time, also. When an `EventSearchRepository` is needed, a concrete type is generated and the necessary dependencies are passed in when it is constructed. The return type is the Protocol or Interface type, NOT the concrete implementation.

This example lacks an important use case, which is when one component managed by the DC is a dependency of another component in the DC. Imagine if instead of the current location management system being an external RDS component, it was declared and written in this package. Knowing that the current location's datastore would contain the information we need, you might be tempted to just make a parameter for `CurrentLocationDatastore` as part of the `EventDiscoveryService` initializer. This would be a serious mistake, because you have just made one type directly dependent upon another type. The correct way here would be to have the `CurrentLocationDatastore` also comply with the `CurrentLocationProvider` interface. This way, any object that conforms to the interface would be passable to the service. In the future, if something needed to be changed, it would be a simple matter of swapping out the implementations instead of rewriting the signature of the event discovery service.

```swift
final class EventDiscoveryDependencyContainer: Sendable {
    init(
        hostProvider: HostProvider,
        eventDiscoveryAPIKeyProvider: EventDiscoveryAPIKeyProvider,
        eventSearchAPIKeyProvider: EventSearchAPIKeyProvider
    ) {
        self.hostProvider = hostProvider
        self.eventDiscoveryAPIKeyProvider = eventDiscoveryAPIKeyProvider
        self.eventSearchAPIKeyProvider = eventSearchAPIKeyProvider

        self.eventDiscoveryDatastore = MainEventDiscoveryDatastore(
            coreDatastore: KeyedMemoryDatastore()
        )
        self.eventSearchDatastore = MainEventSearchDatastore(
            coreDatastore: KeyedMemoryDatastore()
        )

        // Held as its concrete type, because it is published under two
        // protocols: `CurrentLocationDatastore` inside this framework, and
        // `CurrentLocationProvider` to everything outside it.
        self.currentLocationDatastore = MainCurrentLocationDatastore()
    }

    func makeEventSearchRepository() -> any EventSearchRepository { /* ... */ }

    func makeEventDiscoveryRepository() -> any EventDiscoveryRepository { /* ... */ }

    private func makeEventSearchService() -> any EventSearchService { /* ... */ }

    private func makeEventDiscoveryService() -> any EventDiscoveryService {
        // Passed AS the Provider. No cast is involved or possible: the
        // conformance below is what makes this expression type-check, and it is
        // why nothing here depends on `MainCurrentLocationDatastore`.
        MainEventDiscoveryService(
            hostProvider: hostProvider,
            apiKeyProvider: eventDiscoveryAPIKeyProvider,
            currentLocationProvider: currentLocationDatastore
        )
    }

    private let hostProvider: HostProvider
    private let eventDiscoveryAPIKeyProvider: EventDiscoveryAPIKeyProvider
    private let eventSearchAPIKeyProvider: EventSearchAPIKeyProvider
    private let eventSearchDatastore: any EventSearchDatastore
    private let currentLocationDatastore: MainCurrentLocationDatastore
    private let eventDiscoveryDatastore: any EventDiscoveryDatastore
}
```

### Organizing Dependency Containers

Because Dependency Containers are the core mechanism for fetching Repositories, it is necessary to maintain them in some organized fashion. To that end, Dependency Containers can contain references to other Dependency Containers. Further, since DCs have somewhat limited logic, making unit and integration testing unnecessary, it is acceptable that one DC create another DC directly without insisting that they use Dependency Injection.

It is likely that the Application being created will have RDS triads build for its own purpose. Therefore, it too will have Providers, and will need some mechanism for handling the resultant complexity. Because of that, an app-level Dependency Container will be needed. The `AppDependencyContainer` can then be an excellent point where Package-level DCs can be constructed for use in the rest of the app.

Given our previous example, our App could create an `AppDependencyContainer` and have as a member property a reference to a constructed `EventDiscoveryDependencyContainer`. This container can be constructed lazily, leaving the initialization until needed. Then, instead of numerous Dependency Containers having to be located in the application code, only a single instance of the `AppDependencyContainer` will need to be. Any components that need a Repository will be able to then ask that single DC for a child DC and be able to fetch the Repository that they need.

Finally, it is vitally important to have only a single instance of any particular DC. Since DCs contain the state of the various RDS parts, having multiple instances means multiple instances of datastores. This WILL lead to state mismanagement and subtle infuriating errors.

Two things follow, and neither is optional.

**Hold children as `let`, built in `init`.** A `lazy var` on a shared container is
not atomic: two first callers can each run the initialiser and each construct a
child container with its own Datastores over the same storage. The rule above is
what makes that catastrophic, and a `lazy var` is the most common way to violate
it by accident. Containers are cheap - build them eagerly.

**Own the single instance; do not advertise it.** A `static let shared` is the
obvious way to guarantee one instance, and it contradicts the Provider chapter,
which exists to argue that a component should be handed what it needs instead of
reaching for a global. It also makes a consumer's dependencies invisible at the
call site and impossible to substitute in a test. Construct the root container
once in the application entry point and pass it down - through the SwiftUI
environment, or as a constructor argument. Uniqueness then becomes a property of
the object graph rather than a rule upheld by convention.

## Putting It All Together

Now that we have explained the basic moving parts needed to create a Package, we can start the process of creating one. The initial analysis our specific needs should make some determination of the behavior that the Package should provide, the data that will be passed back and forth, and the potential lifespan of the data. With these data in hand, we can start defining the various parts of our Package.

### Models

The arguments passed back and forth from the Services dictate how to build the models. For each model, some mechanism is needed to convert the object into something that can be passed to the Service. In most cases, this will be JSON. Because of this, you should ensure that these models use the platform specific mechanisms needed to serialize and deserialize the contents to this format.

Care should be given in creating the easist implementation of Models for use by the client. In some cases it is necessary to create two different "implementations" of a Model: one for Client use and one for Service use. The notable reason here might be because the Service needs extra information that is provided by a Provider that the Client use of the Model doesn't care about. Breaking the implementation of the Model into internal and external instances will improve the user experience of the Package and lead to less misuse of the Model.

### Service

Since the Service is the means by which behaviors are provided, this is the next place to work on. Like all components in a Package, start creating a `protocol` or `interface` to serve as an interface. Then, provide method declarations that will facilitate the functionality. Remember to declare the return types of all methods are asynchronous in the platform correct manner, even those that return is void, so that the calls can be `async` in their implementation classes.

When creating the signatures of the Service interface, remember to abstract the actual details of the mechanism you are connecting to. Don't use terms such as "put", "post", and "patch", for example, when the Service is abstracting a REST service. Prefer more generic terms such as "save", "update", or "delete".

### Datastore

Once a Service and its Models have been defined, it is time to move to defining the Datastore. Recall that the purpose of the Datastore is to limit the need for calls to the Service, or just to retain data for future use in those RDS implementations that lack a Service. Understanding the lifespan of the Model is key to creating the Datastore.

For event discovery data, as an example, the lifespan of an object can be measured by the `Cache-Control` header's `max-age` value. Models can either declare a "lifespan" parameter or perhaps be wrapped by a generic class that provides a "time to live" property and methods to handle it. This model could retain both the Event object and a date object for when the event data has expired. Instead of saving event data directly, the Datastore implementations are designed to save instances of this type of object. When a record is requested from the `EventDiscoveryDatastore`, the record requested is checked both for the presence of the record AND for the expiration. If it is expired, null is returned, exactly as if the record was not there. In the normal RDS flow, this then triggers the Repository to request for this record from the Service, thus getting the most up-to-date data available.

For data where the Service contains the "source of truth", the datastore would only be fetched if the service call fails for some reason. In this case, care must be taken to ensure that server failures not become "log and forget," since long-term faults in the service will lead to stale data being used by the app continuously.

### Repository

The Repository is the next part that you will create. In cases where the Repository and Service have the same signatures, defining the interface is simply a matter of cutting and pasting. Do not reuse the same interface for both, though, because there is no guarantee that they will remain the same in the future. Ideally, methods in a repository should have as few parameters as possible. The goal is to make calling the methods of a Repository as friction-free as you can. If you can inject a Provider when a Repository is created, instead of passing in the same value for a call every time it is needed, do so. Finally, try to build your Repositories as if the caller doesn't even know there is a cache or a network service behind it. If something happens in the app that causes the cache for an RDS to no longer be valid, consider injecting a cache clear mechanism into the Datastore as a Provider when the Datastore is constructed. Then, when the app behavior requires the cache being flushed, it just happens, completely behind the scenes.

When you create the implementation of your Repository, the arguments for the constructor should be of the type of your Datastore and Service interfaces, and accept your implementations of the Datastore and Service; Repositories should never create their own Datastores or Services. Indeed, NOTHING in this architecture should create its own dependencies. Also, any Providers that will pass in functionality should also be injected at construction.

It is important to remember that Repositories do not have any state in them, and should be treated as ephemeral. All state that needs to happen during interaction with a Service should be maintained by the Datastore, or Providers that facilitate two-way communication. In any respect, avoid creating multiple sources of truth. In our previous example, we had an Event Discovery RDS and a Current Location RDS, with a `CurrentLocationProvider` that gave the Event Discovery Service the location coordinates to use for event lookups. Since the Current Location RDS provides the location coordinates, whenever the coordinates are needed, use the Provider to get the information. You should NOT get the coordinates, save them in a local variable, and then use that. If you did this, you have now created two sources of "truth", one of which can be out of step with the original.

### Providers

When creating the various components in an RDS set, it will become obvious where extra data will be needed. Extra functionality that will be controlled by outside entities will need to be inserted into the various parts of each Package. In order to accomplish this in a SOLID fashion, you will define Providers that will give the information and functionality needed.

Early on in developing the Package, identify these needed Providers and create interfaces for them. Then, to keep development of the package moving, create conformant classes and use them. When it comes time to integrate the Package into the app as a whole, those Provider implementations can be swapped out for real ones.

### Errors

When creating the parts of the Package, create errors that provide enough information to callers why a particular request failed. The caller may not have the ability to fix the problem, but having the reason why can assist in diagnosing it for the future. Errors should be granular enough to explain what happened at the type level, but not so granular that the caller has to potentially handle dozens of possible fault reasons. When in doubt fewer error types with more explicit information contained in them is better than more errors with less information.

### Dependency Container

The final part that must be created to make a functional Package is the Dependency Container. When defining a DC, think about the Providers that will be given to it from outside and those that will be generated internally. Pass in those external Providers, and make factory methods for the internal ones. Remember that since state is only ever retained in a Datastore, creating a Repository that declares that it can be a Provider for data, and then passing that Provider to another Repository that needs it, is completely appropriate, as long as it is passed AS the Provider.

Do not make the factory methods that return components asynchronous. This will make it hard to request a component from a synchronous method.

## Final Thoughts

This document has attempted to explain both the *why* and the *how* of constructing well-architected software using the RDS pattern. The principles outlined here are applicable across various domains and can be adapted to fit specific project needs. While the examples use an event discovery system, the same patterns apply to any domain requiring clean separation of concerns, testability, and maintainability. The key is understanding the underlying principles and applying them consistently throughout your codebase.

## Example Project Structure

This repository demonstrates the RDS architecture with multiple dependency containers organized hierarchically:

### Dependency Container Hierarchy

```
📂 RDS Project
├── 📁 AppDependencyContainer (root, one instance, created in RDSApp)
│   ├── 📁 EventDiscoveryDependencyContainer
│   │   ├── event-search      (repository + datastore + service + errors)
│   │   └── event-management  (repository + datastore + service + errors)
│   ├── 📁 AuthenticationDependencyContainer
│   │   └── authentication    (repository + session & credential datastores + service)
│   ├── 📁 LocationDependencyContainer   (@MainActor - wraps CLLocationManager)
│   │   ├── current-location  (repository + datastore + service)
│   │   ├── geocoding         (repository + datastore + service)
│   │   └── geofencing        (repository + datastore + service)
│   └── 📁 ViewDependencyContainer
│       └── ViewModels, built from Repositories
└── 📁 Storage (a Framework in its own right, used by all of the above)
    └── keyed-datastore       (memory, file, two-level, expiring)
```

`Storage` is separate because more than one Framework needs a keyed store. Left
inside the Component that happened to want it first, every other Framework would
acquire a dependency on an unrelated domain to get a cache.

### Container Responsibilities

#### 1. AppDependencyContainer

The root container. It owns exactly one instance of each Framework container,
constructed eagerly in `init`, and it is where the application supplies what the
Frameworks declared they need: a logging destination, a clock, an API key, a
keychain service name.

It has no `shared`. The single instance is created in `RDSApp` and passed down
through the SwiftUI environment, so a consumer's dependencies are visible at its
call site and substitutable in a test.

`@MainActor`, because one of its children must be. Everything it hands out is
`Sendable` and usable from any task.

**Location:** [`RDS/AppDependencyContainer.swift`](RDS/AppDependencyContainer.swift)

#### 2. EventDiscoveryDependencyContainer

Two components, each a full triad:

- **event-search** - reads someone else's catalogue. Its store is a two-level
  cache (memory over file) behind a fifteen-minute time-to-live, and it owns the
  in-flight request map that stops N simultaneous misses becoming N service calls.
- **event-management** - the user's own events. Durable, with no expiry, and one
  authoritative record rather than a per-event record plus a list of them.

Only `makeEventSearchRepository()` and `makeEventManagementRepository()` are
public. The Service factories are private, so no caller can reach past a
Repository to bypass its caching or its rules.

**Location:** [`RDS/EventDiscovery/dependency-container/EventDiscoveryDependencyContainer.swift`](RDS/EventDiscovery/dependency-container/EventDiscoveryDependencyContainer.swift)

#### 3. AuthenticationDependencyContainer

A full triad. `SessionDatastore` holds the current session and is the single
source of truth for who is signed in; `CredentialDatastore` is the durable half,
storing a token in the keychain rather than a password. `AuthenticationRepository`
coordinates them with the Service, and is the only thing published.

It also publishes `makeCurrentUserProvider()`. That is the cross-component rule in
practice: the session datastore conforms to `CurrentUserProvider` and is handed out
*as* that Provider, so nothing outside this Framework depends on how session state
is held.

**Location:** [`RDS/Authentication/dependency-container/AuthenticationDependencyContainer.swift`](RDS/Authentication/dependency-container/AuthenticationDependencyContainer.swift)

#### 4. LocationDependencyContainer

`@MainActor`, and a documented deviation: `CLLocationManager` is main-affine and
its delegate callbacks must land in one predictable isolation domain. The factories
remain synchronous and every Repository they return is `Sendable`, so the isolation
stops here.

Each component gets its own `CLLocationManager`. A manager has a single `delegate`
slot, so sharing one means whichever component attaches second silently takes
ownership of every callback - which is how geofence events end up delivered to a
delegate that ignores them.

`makeCurrentLocationProvider()` publishes the Repository, not the Datastore, so a
consumer inherits the permission check and the last-known-location fallback rather
than a raw cached value that may never have been populated.

**Location:** [`RDS/Location/dependency-container/LocationDependencyContainer.swift`](RDS/Location/dependency-container/LocationDependencyContainer.swift)

#### 5. ViewDependencyContainer

Builds ViewModels from the root container's flat factory methods - never by
reaching through one container into another's children. A view receives a finished
ViewModel and learns nothing about which Frameworks were involved.

**Location:** [`RDS/Views/dependency-container/ViewDependencyContainer.swift`](RDS/Views/dependency-container/ViewDependencyContainer.swift)

### Usage Examples

#### Basic Usage - Getting a Repository

```swift
// The root container is created once, in the app entry point, and passed down.
// There is no `.shared`: see the Provider chapter on why a component should be
// handed what it needs rather than reach for a global.
let appContainer = AppDependencyContainer(
    logProvider: OSLogLoggingProvider(category: "app"),
    dateProvider: SystemDateProvider(),
    eventSearchAPIKeyProvider: BundleEventSearchAPIKeyProvider(),
    keychainService: "com.example.session"
)

// Ask for a Repository - never for the Service or Datastore behind it.
let eventRepository = appContainer.makeEventSearchRepository()

let event = try await eventRepository.getEvent(byId: "evt123")
```

#### Using ViewModels with Dependency Injection

```swift
// In your SwiftUI View. The ViewModel arrives finished; the view knows nothing
// about which frameworks were involved in building it.
struct HomeView: View {
    let viewModel: HomeViewModel

    var body: some View {
        List(viewModel.events) { event in
            Text(event.name)
        }
        .task {
            await viewModel.start()
        }
    }
}

// The parent owns it, so it is created once rather than on every re-evaluation
// of the view's body.
struct RootView: View {
    init(viewDependencyContainer: ViewDependencyContainer) {
        _homeViewModel = State(initialValue: viewDependencyContainer.makeHomeViewModel())
    }

    var body: some View {
        HomeView(viewModel: homeViewModel)
    }

    @State private var homeViewModel: HomeViewModel
}
```

#### Accessing Framework-Specific Containers

```swift
// Frameworks reach each other through Provider protocols, published by the
// container that owns the state. Never through another container's children.
let currentUser: any CurrentUserProvider = appContainer.makeCurrentUserProvider()
let currentLocation: any CurrentLocationProvider = appContainer.makeCurrentLocationProvider()

// Repositories, not Services. A public Service factory would let a caller
// bypass every business rule and cache the Repository exists to apply.
let authRepository = appContainer.makeAuthenticationRepository()
let locationRepository = appContainer.makeLocationRepository()
```

#### Using Multiple Services Together

```swift
// A ViewModel takes Repositories and holds no data of its own beyond what it is
// told. Observing the Repository's stream - rather than fetching a private copy -
// is what stops two screens showing the same data from drifting apart.
@Observable
@MainActor
final class HomeViewModel {
    private(set) var events: [Event] = []

    init(eventManagementRepository: any EventManagementRepository) {
        self.eventManagementRepository = eventManagementRepository
    }

    func start() async {
        let changes = await eventManagementRepository.observeEvents()
        for await events in changes {
            self.events = events
        }
    }

    private let eventManagementRepository: any EventManagementRepository
}
```

### Benefits of This Architecture

1. **Separation of Concerns**: Each container manages its own domain
2. **Testability**: A Repository's Datastore and Service are constructor parameters, so a test substitutes both and drives the logic between them directly. `RDSTests` exercises this - the doubles are ordinary types, with no mocking framework involved
3. **Maintainability**: Changes to one container don't affect others
4. **Scalability**: New containers can be added without modifying existing code
5. **Type Safety**: All dependencies are strongly typed, and the graph compiles in Swift 6 language mode, so isolation mistakes are build failures rather than intermittent bugs
6. **Single Source of Truth**: State lives in a Datastore, and consumers that must not drift apart observe its change stream rather than each holding a fetched copy

### Adding New Containers

To add a new dependency container:

1. Create the container class in an appropriate directory
2. Define factory methods for your components
3. Add the container as a `let` property of `AppDependencyContainer`, constructed in its `init`
4. Update `ViewDependencyContainer` if ViewModels need the new services

Example:

```swift
// 1. Create new container
public class NotificationDependencyContainer {
    public init() {
        self.notificationManager = NotificationManager()
    }
    
    public func makeNotificationService() -> NotificationService {
        MainNotificationService(manager: self.notificationManager)
    }
    
    private let notificationManager: NotificationManager
}

// 2. Add to AppDependencyContainer
public lazy var notificationDependencyContainer: NotificationDependencyContainer = {
    NotificationDependencyContainer()
}()

// 3. Add convenience method
public func makeNotificationService() -> NotificationService {
    return notificationDependencyContainer.makeNotificationService()
}
```

### Best Practices

1. **Keep Containers Focused**: Each container should manage a single domain
2. **Build Children Eagerly**: Hold them as `let`, constructed in `init`. Containers are cheap, and a `lazy var` on a shared container is a race that can duplicate the Datastores that must be unique
3. **Own the Single Instance, Don't Advertise It**: One root container, created in the app entry point and passed down. No `static let shared`
4. **Inject Dependencies**: Never create dependencies directly in ViewModels
5. **Use Protocols**: Always reference dependencies via protocols/interfaces, and return protocol types from factories
6. **Publish Repositories Only**: Service and Datastore factories stay private, or callers will bypass the rules a Repository exists to apply
7. **Keep Isolation at the Container**: A container may be `@MainActor` when it wraps a main-affine API, but everything it hands out stays `Sendable`
8. **Document Responsibilities**: Clearly document what each container manages
