public import Cardinal

/// A cache that is a plain value and holds at most `capacity` entries, letting the oldest go first. It has no
/// lock: whoever holds the value owns it (an actor, a task, or a `Lock` of the owner's own), and it is `Sendable`
/// exactly when its keys and values are.
///
/// It is spelled `Cache<Key, Value>.Bounded` where the keys and values are `Sendable`, as `Cache` asks of its
/// own, and by this name where they are not.
public struct __CacheBounded<Key: Hashable, Value> {
    @usableFromInline
    var entries: [Key: Value] = [:]

    /// The keys in the order they were first inserted, oldest first.
    @usableFromInline
    var order: [Key] = []

    /// How many entries the cache holds before a new key lets the oldest go.
    public let capacity: Cardinal

    /// A cache that holds `capacity` entries. Traps unless `capacity` is positive.
    @inlinable
    public init(capacity: Cardinal) {
        precondition(capacity > .zero, "Cache.Bounded capacity must be positive")
        self.capacity = capacity
    }
}

extension Cache {
    /// `__CacheBounded` of this cache's keys and values.
    public typealias Bounded = __CacheBounded<Key, Value>
}

extension __CacheBounded: Sendable where Key: Sendable, Value: Sendable {}

extension __CacheBounded {

    @inlinable
    public mutating func insert(_ value: Value, forKey key: Key) {
        if entries.updateValue(value, forKey: key) != nil {

            return
        }
        order.append(key)
        if entries.count > Int(clamping: capacity) {
            let oldest = order.removeFirst()
            entries.removeValue(forKey: oldest)
        }
    }
}

extension __CacheBounded {

    @inlinable
    public func value(forKey key: Key) -> Value? {
        entries[key]
    }

    @inlinable
    public var count: Int { entries.count }

    @inlinable
    public var isEmpty: Bool { entries.isEmpty }
}

extension __CacheBounded {

    @discardableResult
    @inlinable
    public mutating func removeValue(forKey key: Key) -> Value? {
        guard let value = entries.removeValue(forKey: key) else {
            return nil
        }
        if let index = order.firstIndex(of: key) {
            order.remove(at: index)
        }
        return value
    }

    @inlinable
    public mutating func removeAll() {
        entries.removeAll()
        order.removeAll()
    }
}

extension __CacheBounded {

    @inlinable
    public mutating func filter(_ isIncluded: (Key, Value) -> Bool) {
        var retained: [Key] = []
        retained.reserveCapacity(order.count)
        for key in order {
            guard let value = entries[key] else { continue }
            if isIncluded(key, value) {
                retained.append(key)
            } else {
                entries.removeValue(forKey: key)
            }
        }
        order = retained
    }
}
