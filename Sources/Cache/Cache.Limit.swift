public import Cardinal

public struct __CacheLimit: Hashable, Sendable {
    public var count: Cardinal?

    public var cost: __CacheCost?

    @inlinable
    public init(count: Cardinal? = nil, cost: __CacheCost? = nil) {
        self.count = count
        self.cost = cost
    }
}

extension __CacheRecent {
    public typealias Limit = __CacheLimit
}
