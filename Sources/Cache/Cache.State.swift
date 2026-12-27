extension Cache {

    @usableFromInline
    struct State {
        @usableFromInline
        var entries: [Key: Entry] = [:]

        @usableFromInline
        var next: UInt64 = 0

        @inlinable
        package init() {}
    }
}

extension Cache.State {
    @usableFromInline
    mutating func action(for key: Key) -> Cache.Action {
        switch entries[key]?.state {
        case .ready(let value): .returnValue(value)
        case .computing: .join
        case nil: .compute(begin(key))
        }
    }

    @inlinable
    mutating func begin(_ key: Key) -> UInt64 {
        enter(.computing(Cache.Entry.Waiters()), for: key)
    }

    @inlinable
    mutating func keep(_ value: Value, for key: Key) {
        _ = enter(.ready(value), for: key)
    }

    @inlinable
    mutating func enter(_ entry: Cache.Entry.State, for key: Key) -> UInt64 {
        defer { next &+= 1 }
        entries[key] = Cache.Entry(number: next, state: entry)
        return next
    }
}
