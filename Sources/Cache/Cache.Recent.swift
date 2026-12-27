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
    public var count: Int { Int(bitPattern: used.count) }

    @inlinable
    public var isEmpty: Bool { count == 0 }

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
        guard let place = places[key],
            case let position = Int(bitPattern: place),
            (0..<nodes.count).contains(position)
        else { return nil }
        let value = nodes[position].element?.value
        renew(place)
        return value
    }

    @inlinable
    public mutating func insert(_ value: Value, forKey key: Key, cost: Cost = .zero) {
        if let place = places[key] {
            replace(value, cost: cost, at: place)
            renew(place)
        } else {
            places[key] = append(Entry(key: key, value: value, cost: cost))
        }
        total &+= cost.wide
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
        if let count = bounds.count, self.count > Int(clamping: count) { return true }
        if let cost = bounds.cost, total > cost.wide { return true }
        return false
    }

    @inlinable
    mutating func settle() {
        while exceeds, let entry = remove(at: used.head) {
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
        let position = Int(bitPattern: vacant.head)
        if (0..<nodes.count).contains(position) {
            place = vacant.head
            nodes[position].element = entry
            vacant = unlinked(place, from: vacant)
        } else {
            place = Index<Node>(Ordinal(UInt(nodes.count)))
            nodes.append(Node(links: InlineArray(repeating: used.sentinel), element: entry))
        }
        used = appended(place, to: used)
        return place
    }

    @inlinable
    mutating func replace(_ value: Value, cost: Cost, at place: Index<Node>) {
        let position = Int(bitPattern: place)
        if (0..<nodes.count).contains(position), let held = nodes[position].element?.cost {
            total &-= held.wide
            nodes[position].element?.value = value
            nodes[position].element?.cost = cost
        }
    }

    @inlinable
    mutating func remove(at place: Index<Node>) -> Entry? {
        used = unlinked(place, from: used)
        let position = Int(bitPattern: place)
        guard (0..<nodes.count).contains(position), let entry = nodes[position].element.take() else { return nil }
        vacant = appended(place, to: vacant)
        total &-= entry.cost.wide
        return entry
    }
}

extension __CacheRecent {
    @inlinable
    static func link(_ nodes: borrowing MutableSpan<Node>, of place: Index<Node>, _ slot: Int) -> Index<Node> {
        let position = Int(bitPattern: place)
        guard (0..<nodes.count).contains(position) else { return place }
        return nodes[position].links[slot & 1]
    }

    @inlinable
    static func link(_ nodes: inout MutableSpan<Node>, of place: Index<Node>, _ slot: Int, to target: Index<Node>) {
        let position = Int(bitPattern: place)
        if (0..<nodes.count).contains(position) { nodes[position].links[slot & 1] = target }
    }

    @inlinable
    mutating func appended(_ place: Index<Node>, to header: Link<2>.Header<Node>) -> Link<2>.Header<Node> {
        var header = header
        var nodes = nodes.mutableSpan
        Link<2>.append(
            place,
            header: &header,
            setLink: { Self.link(&nodes, of: $0, $1, to: $2) }
        )
        return header
    }

    @inlinable
    mutating func unlinked(_ place: Index<Node>, from header: Link<2>.Header<Node>) -> Link<2>.Header<Node> {
        var header = header
        var nodes = nodes.mutableSpan
        Link<2>.unlink(
            place,
            header: &header,
            getLink: { Self.link(nodes, of: $0, $1) },
            setLink: { Self.link(&nodes, of: $0, $1, to: $2) }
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
