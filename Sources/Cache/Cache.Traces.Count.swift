public import Cardinal

extension __CacheTraces {
    /// How often a value was found, how often one was kept, and how many keys were forgotten.
    public struct Count: Sendable, Hashable {
        public var found: Cardinal
        public var made: Cardinal
        public var forgotten: Cardinal

        @inlinable
        public init(found: Cardinal = .zero, made: Cardinal = .zero, forgotten: Cardinal = .zero) {
            self.found = found
            self.made = made
            self.forgotten = forgotten
        }
    }
}
