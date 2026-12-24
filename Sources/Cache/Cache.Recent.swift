public import Cardinal
public import Link

public struct __CacheRecent<Key: Hashable, Value> {

    @usableFromInline
    var places: [Key: Index<Node>] = [:]

    @usableFromInline
    var nodes: [Node] = []

    @usableFromInline
    var used = Link<2>.Header<Node>(sentinel: Index<Node>(Ordinal(UInt.max)))

    @usableFromInline
    var vacant = Link<2>.Header<Node>(sentinel: Index<Node>(Ordinal(UInt.max)))

    @usableFromInline
    var total: Int128 = 0

    @usableFromInline
    var bounds: Limit

    @inlinable
    public init(limit: Limit = Limit()) {
        self.bounds = limit
    }
}

extension Cache {
    public typealias Recent = __CacheRecent<Key, Value>
}

extension __CacheRecent: Sendable where Key: Sendable, Value: Sendable {}

extension __CacheRecent {
    @inlinable
    public var limit: Limit {
        get { bounds }
        set {
            bounds = newValue
            settle()
        }
    }

    @inlinable
    public var count: Int { places.count }

    @inlinable
    public var isEmpty: Bool { places.isEmpty }

    @inlinable
    public var cost: Cost { Cost(clamping: total) }

    @inlinable
    public func contains(_ key: Key) -> Bool { places[key] != nil }

    @inlinable
    public var keys: some Swift.Collection<Key> { places.keys }
}

extension __CacheRecent {
    @inlinable
    public mutating func value(forKey key: Key) -> Value? {
        guard let place = places[key] else { return nil }
        renew(place)
        return nodes[Int(bitPattern: place)].element?.value
    }

    @inlinable
    public mutating func insert(_ value: Value, forKey key: Key, cost: Cost = .zero) {
        if let place = places[key] {
            total -= nodes[Int(bitPattern: place)].element?.cost.wide ?? 0
            nodes[Int(bitPattern: place)].element?.value = value
            nodes[Int(bitPattern: place)].element?.cost = cost
            renew(place)
        } else {
            places[key] = append(Entry(key: key, value: value, cost: cost))
        }
        total += cost.wide
        settle()
    }

    @discardableResult
    @inlinable
    public mutating func removeValue(forKey key: Key) -> Value? {
        guard let place = places.removeValue(forKey: key) else { return nil }
        let entry = remove(at: place)
        settle()
        return entry?.value
    }

    @inlinable
    public mutating func removeAll() {
        self = Self(limit: bounds)
    }
}

extension __CacheRecent {
    @inlinable
    var exceeds: Bool {
        if let count = bounds.count, places.count > Int(clamping: count) { return true }
        if let cost = bounds.cost, total > cost.wide { return true }
        return false
    }

    @inlinable
    mutating func settle() {
        while !isEmpty, exceeds {
            guard let entry = remove(at: used.head) else { return }
            places.removeValue(forKey: entry.key)
        }
    }

    @inlinable
    mutating func renew(_ place: Index<Node>) {
        guard place != used.tail else { return }
        used = unlinked(place, from: used)
        used = appended(place, to: used)
    }

    @inlinable
    mutating func append(_ entry: Entry) -> Index<Node> {
        let place: Index<Node>
        if vacant.head == vacant.sentinel {
            place = Index<Node>(Ordinal(UInt(nodes.count)))
            nodes.append(Node(links: InlineArray(repeating: used.sentinel), element: entry))
        } else {
            place = vacant.head
            vacant = unlinked(place, from: vacant)
            nodes[Int(bitPattern: place)].element = entry
        }
        used = appended(place, to: used)
        return place
    }

    @inlinable
    mutating func remove(at place: Index<Node>) -> Entry? {
        used = unlinked(place, from: used)
        vacant = appended(place, to: vacant)
        guard let entry = nodes[Int(bitPattern: place)].element.take() else { return nil }
        total -= entry.cost.wide
        return entry
    }
}

extension __CacheRecent {
    @inlinable
    mutating func appended(_ place: Index<Node>, to header: Link<2>.Header<Node>) -> Link<2>.Header<Node> {
        var header = header
        Link<2>.append(
            place,
            header: &header,
            getLink: { nodes[Int(bitPattern: $0)].links[$1] },
            setLink: { nodes[Int(bitPattern: $0)].links[$1] = $2 }
        )
        return header
    }

    @inlinable
    mutating func unlinked(_ place: Index<Node>, from header: Link<2>.Header<Node>) -> Link<2>.Header<Node> {
        var header = header
        Link<2>.unlink(
            place,
            header: &header,
            getLink: { nodes[Int(bitPattern: $0)].links[$1] },
            setLink: { nodes[Int(bitPattern: $0)].links[$1] = $2 }
        )
        return header
    }
}

extension __CacheRecent: Equatable where Value: Equatable {
    @inlinable
    public static func == (lhs: Self, rhs: Self) -> Bool {
        guard lhs.bounds == rhs.bounds, lhs.count == rhs.count else { return false }
        var first = lhs.makeIterator()
        var second = rhs.makeIterator()
        while let entry = first.entry() {
            guard entry == second.entry() else { return false }
        }
        return true
    }
}

extension __CacheRecent {
    @usableFromInline
    typealias Node = Link<2>.Node<Entry?>
}
