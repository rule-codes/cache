public import Cardinal
public import Hash

public struct __CacheTraces<Key: Hashable, Value> {
    @usableFromInline
    var spans: __CacheSpans<Hash.Once<Key>, [Kept]>

    @usableFromInline
    var next = 0

    public let variants: Cardinal

    @usableFromInline
    var counts = Count()

    @inlinable
    public init(capacity: Cardinal, variants: Cardinal = .one) {
        precondition(variants > .zero, "Cache.Traces variants must be positive")
        self.variants = variants
        self.spans = __CacheSpans(capacity: capacity)
    }
}

extension Cache {
    public typealias Traces = __CacheTraces<Key, Value>
}

extension __CacheTraces {
    @inlinable
    public mutating func found(_ key: Hash.Once<Key>, where holds: (Value) -> Bool = { _ in true }) -> Kept? {
        guard let found = spans.value(for: key)?.first(where: { holds($0.value) }) else { return nil }
        counts.found += .one
        return found
    }

    @inlinable
    @discardableResult
    public mutating func keep(_ value: Value, for key: Hash.Once<Key>) -> Kept {
        let kept = Kept(value: value, number: next)
        next += 1
        counts.made += .one
        var list = spans.value(for: key) ?? []
        list.insert(kept, at: 0)
        if list.count > Int(clamping: variants) { list.removeLast() }
        counts.forgotten += Cardinal(UInt(spans.keep(list, for: key).count))
        return kept
    }

    @inlinable
    public mutating func value<E: Swift.Error>(for key: Key, make: () throws(E) -> Value) throws(E) -> Kept {
        let key = Hash.Once(key)
        if let found = found(key) { return found }
        return keep(try make(), for: key)
    }
}

extension __CacheTraces {
    @inlinable
    public var counted: Count { counts }
}

extension __CacheTraces: Sendable where Key: Sendable, Value: Sendable {}
