public import Link

extension __CacheRecent {
    public struct Iterator {
        @usableFromInline
        let nodes: [Node]

        @usableFromInline
        let end: Index<Node>

        @usableFromInline
        var place: Index<Node>

        @inlinable
        init(_ recent: __CacheRecent) {
            self.nodes = recent.nodes
            self.end = recent.used.sentinel
            self.place = recent.used.head
        }
    }
}

extension __CacheRecent.Iterator: Sendable where Key: Sendable, Value: Sendable {}

extension __CacheRecent.Iterator {
    @inlinable
    mutating func entry() -> __CacheRecent.Entry? {
        guard place != end else { return nil }
        let node = nodes[Int(bitPattern: place)]
        place = node.links[0]
        return node.element
    }
}

extension __CacheRecent.Iterator: IteratorProtocol {
    @inlinable
    public mutating func next() -> (key: Key, value: Value)? {
        entry().map { ($0.key, $0.value) }
    }
}

extension __CacheRecent: Swift.Sequence {
    @inlinable
    public func makeIterator() -> Iterator { Iterator(self) }

    @inlinable
    public var underestimatedCount: Int { count }
}
