public struct __CacheCost: Hashable, Sendable {
    public let rawValue: Int

    @inlinable
    public init(_ value: some BinaryInteger) {
        self.rawValue = Int(value)
    }

    @inlinable
    public init(clamping value: some BinaryInteger) {
        self.rawValue = Int(clamping: value)
    }
}

extension __CacheRecent {
    public typealias Cost = __CacheCost
}

extension __CacheCost {
    @inlinable
    public static var zero: Self { Self(0) }

    @inlinable
    var wide: Int128 { Int128(self.rawValue) }
}

extension __CacheCost: Comparable {
    @inlinable
    public static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }
}

extension __CacheCost: ExpressibleByIntegerLiteral {
    @inlinable
    public init(integerLiteral value: Int) {
        self.init(value)
    }
}

extension Int {
    @inlinable
    public init(_ cost: __CacheCost) {
        self = cost.rawValue
    }
}
