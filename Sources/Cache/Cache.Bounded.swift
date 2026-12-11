public import Cardinal

public struct __CacheBounded<Key: Hashable, Value> {
    @usableFromInline
    var entries: [Key: Value] = [:]

    @usableFromInline
    var order: [Key] = []

    public let capacity: Cardinal

    @inlinable
    public init(capacity: Cardinal) {
        precondition(capacity > .zero, "Cache.Bounded capacity must be positive")
        self.capacity = capacity
    }
}

extension Cache {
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
