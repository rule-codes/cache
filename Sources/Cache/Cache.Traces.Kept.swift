extension __CacheTraces {
    /// A value a key keeps, and its number: no other value this table kept has it.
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
