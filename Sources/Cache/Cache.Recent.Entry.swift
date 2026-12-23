extension __CacheRecent {
    @usableFromInline
    struct Entry {
        @usableFromInline
        let key: Key

        @usableFromInline
        var value: Value

        @usableFromInline
        var cost: Cost

        @inlinable
        init(key: Key, value: Value, cost: Cost) {
            self.key = key
            self.value = value
            self.cost = cost
        }
    }
}

extension __CacheRecent.Entry: Sendable where Key: Sendable, Value: Sendable {}

extension __CacheRecent.Entry: Equatable where Value: Equatable {}
