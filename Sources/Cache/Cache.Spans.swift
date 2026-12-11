public import Cardinal

public struct __CacheSpans<Key: Hashable, Value> {
    @usableFromInline
    var current: [Key: (value: Value, cost: Int)] = [:]

    @usableFromInline
    var previous: [Key: (value: Value, cost: Int)] = [:]

    @usableFromInline
    var shadowed: Set<Key> = []

    @usableFromInline
    var filled = 0

    public let capacity: Cardinal

    @inlinable
    public init(capacity: Cardinal) {
        precondition(capacity > .zero, "Cache.Spans capacity must be positive")
        self.capacity = capacity
    }
}

extension Cache {
    public typealias Spans = __CacheSpans<Key, Value>
}

extension __CacheSpans {
    @inlinable
    public mutating func value(for key: Key) -> Value? {
        if let found = current[key] { return found.value }
        guard let found = previous[key] else { return nil }
        current[key] = found
        filled += found.cost
        return found.value
    }

    @inlinable
    @discardableResult
    public mutating func keep(_ value: Value, for key: Key, cost: Cardinal = .one) -> [Key: Value] {
        let cost = Int(clamping: cost)
        var released: [Key: Value] = [:]
        if let held = current[key] {
            filled -= held.cost
            if previous[key] != nil { shadowed.insert(key) }
        } else if filled >= Int(clamping: capacity) {
            released = turn()
        }
        if previous[key] != nil, current[key] == nil { shadowed.insert(key) }
        current[key] = (value, cost)
        filled += cost
        return released
    }

    @inlinable
    @discardableResult
    public mutating func turn() -> [Key: Value] {
        var released: [Key: Value] = [:]
        for (old, entry) in previous where current[old] == nil || shadowed.contains(old) { released[old] = entry.value }
        shadowed = []
        previous = current
        current = [:]
        filled = 0
        return released
    }

    @inlinable
    public mutating func value<E: Swift.Error>(for key: Key, make: () throws(E) -> Value) throws(E) -> Value {
        if let found = value(for: key) { return found }
        let made = try make()
        keep(made, for: key)
        return made
    }

    @inlinable
    public func contains(_ key: Key) -> Bool {
        current[key] != nil || previous[key] != nil
    }

    @inlinable
    public var count: Int {
        current.count + previous.keys.count { current[$0] == nil }
    }

    @inlinable
    public mutating func removeAll() {
        current = [:]
        previous = [:]
        shadowed = []
        filled = 0
    }
}

extension __CacheSpans: Equatable where Value: Equatable {
    @inlinable
    public static func == (first: Self, second: Self) -> Bool {
        first.capacity == second.capacity && first.filled == second.filled
            && Self.same(first.current, second.current) && Self.same(first.previous, second.previous)
    }

    @inlinable
    static func same(_ first: [Key: (value: Value, cost: Int)], _ second: [Key: (value: Value, cost: Int)]) -> Bool {
        guard first.count == second.count else { return false }
        for (key, entry) in first {
            guard let other = second[key], other.value == entry.value, other.cost == entry.cost else { return false }
        }
        return true
    }
}

extension __CacheSpans: Sendable where Key: Sendable, Value: Sendable {}
