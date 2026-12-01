public import Cardinal

public struct __CacheVersioned<Key: Hashable, Value, Version: Comparable> {
    @usableFromInline
    var entries: [Key: Value] = [:]

    @usableFromInline
    var held: Version?

    public let capacity: Cardinal

    @inlinable
    public init(capacity: Cardinal) {
        precondition(capacity > .zero, "Cache.Versioned capacity must be positive")
        self.capacity = capacity
    }
}

extension Cache {
    public typealias Versioned<Version: Comparable> = __CacheVersioned<Key, Value, Version>
}

extension __CacheVersioned: Sendable where Key: Sendable, Value: Sendable, Version: Sendable {}

extension __CacheVersioned {
    @inlinable
    public func value(for key: Key, at version: Version) -> Value? {
        held == version ? entries[key] : nil
    }

    @inlinable
    public mutating func keep(_ value: Value, for key: Key, at version: Version) {
        if let held, version < held { return }
        if held != version || (entries[key] == nil && entries.count >= Int(clamping: capacity)) {
            entries.removeAll(keepingCapacity: true)
            held = version
        }
        entries[key] = value
    }

    @inlinable
    public var count: Int { entries.count }

    @inlinable
    public var version: Version? { held }
}
