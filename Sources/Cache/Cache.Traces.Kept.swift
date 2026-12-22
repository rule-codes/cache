extension __CacheTraces {
    public struct Kept {
        public let value: Value
        public let number: Int

        @inlinable
        init(value: Value, number: Int) {
            self.value = value
            self.number = number
        }
    }
}

extension __CacheTraces.Kept: Sendable where Key: Sendable, Value: Sendable {}

extension __CacheTraces.Kept: Swift.Equatable where Key: Swift.Equatable, Value: Swift.Equatable {}
extension __CacheTraces.Kept: Swift.Hashable where Key: Swift.Hashable, Value: Swift.Hashable {}
