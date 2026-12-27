#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Cache
    import Cardinal
    import Hash
    import Testing

    extension Allocations {
        @Test
        func `Cache.Bounded makes no allocation on stored keys`() {
            var bounded = Cache<Int, Int>.Bounded(capacity: Cardinal(UInt(8)))
            bounded.insert(1, forKey: 1)
            bounded.insert(2, forKey: 2)
            Self.record("__CacheBounded.insert(_:forKey:)", expected: 0) { bounded.insert(1, forKey: 1) }
            Self.record("__CacheBounded.value(forKey:)", expected: 0) { Benchmark.consume(bounded.value(forKey: 1)) }
            Self.record("__CacheBounded.count", expected: 0) { Benchmark.consume(bounded.count) }
            Self.record("__CacheBounded.isEmpty", expected: 0) { Benchmark.consume(bounded.isEmpty) }
            Self.record("__CacheBounded.removeValue(forKey:)", expected: 0) {
                Benchmark.consume(bounded.removeValue(forKey: 99))
            }
            Self.record("__CacheBounded.filter(_:)", expected: 0) { bounded.filter { _, _ in true } }
            Self.record("__CacheBounded.removeAll()", expected: 0) { bounded.removeAll() }
        }

        @Test
        func `Cache.Recent makes no allocation on stored keys`() {
            var recent = Cache<Int, Int>.Recent(limit: .init(count: 8, cost: 64))
            for key in 0..<9 { recent.insert(key, forKey: key, cost: 1) }
            let same = recent
            _ = recent.value(forKey: 1)
            Self.record("__CacheRecent.insert(_:forKey:cost:)", expected: 0) { recent.insert(1, forKey: 9, cost: 1) }
            Self.record("__CacheRecent.value(forKey:)", expected: 0) { Benchmark.consume(recent.value(forKey: 5)) }
            Self.record("__CacheRecent.contains(_:)", expected: 0) { Benchmark.consume(recent.contains(5)) }
            Self.record("__CacheRecent.count", expected: 0) { Benchmark.consume(recent.count) }
            Self.record("__CacheRecent.isEmpty", expected: 0) { Benchmark.consume(recent.isEmpty) }
            Self.record("__CacheRecent.cost", expected: 0) { Benchmark.consume(recent.cost) }
            Self.record("__CacheRecent.keys", expected: 0) { Benchmark.consume(recent.keys.count) }
            Self.record("__CacheRecent.==(_:_:)", expected: 0) { Benchmark.consume(recent == same) }
            Self.record("__CacheRecent.makeIterator()", expected: 0) {
                for entry in recent { Benchmark.consume(entry.value) }
            }
            var iterator = recent.makeIterator()
            Self.record("__CacheRecent.Iterator.next()", expected: 0) { Benchmark.consume(iterator.next()?.value) }
            Self.record("__CacheRecent.underestimatedCount", expected: 0) {
                Benchmark.consume(recent.underestimatedCount)
            }
            Self.record("__CacheRecent.removeValue(forKey:)", expected: 0) {
                Benchmark.consume(recent.removeValue(forKey: 5))
            }
            Self.record("__CacheRecent.limit", expected: 0) { recent.limit.count = 2 }
            Self.record("__CacheRecent.removeAll()", expected: 0) { recent.removeAll() }
        }

        @Test
        func `Cache.Spans makes no allocation on stored keys`() {
            var spans = Cache<Int, Int>.Spans(capacity: Cardinal(UInt(8)))
            spans.keep(1, for: 1)
            spans.keep(2, for: 2)
            let same = spans
            Self.record("__CacheSpans.value(for:)", expected: 0) { Benchmark.consume(spans.value(for: 1)) }
            Self.record("__CacheSpans.keep(_:for:cost:)", expected: 0) {
                Benchmark.consume(spans.keep(1, for: 1, cost: .one))
            }
            Self.record("__CacheSpans.value(for:make:)", expected: 0) {
                Benchmark.consume(spans.value(for: 1, make: { 1 }))
            }
            Self.record("__CacheSpans.contains(_:)", expected: 0) { Benchmark.consume(spans.contains(1)) }
            Self.record("__CacheSpans.count", expected: 0) { Benchmark.consume(spans.count) }
            Self.record("__CacheSpans.==(_:_:)", expected: 0) { Benchmark.consume(spans == same) }
            Self.record("__CacheSpans.turn()", expected: 2) { Benchmark.consume(spans.turn()) }
            Self.record("__CacheSpans.removeAll()", expected: 0) { spans.removeAll() }
        }

        @Test
        func `Cache.Traces makes no allocation on stored keys`() {
            var traces = Cache<Int, Int>.Traces(capacity: Cardinal(UInt(8)))
            let key = Hash.Once(1)
            traces.keep(1, for: key)
            Self.record("__CacheTraces.found(_:where:)", expected: 0) {
                Benchmark.consume(traces.found(key, where: { _ in true }))
            }
            Self.record("__CacheTraces.keep(_:for:)", expected: 1) { Benchmark.consume(traces.keep(1, for: key)) }
            Self.record("__CacheTraces.value(for:make:)", expected: 0) {
                Benchmark.consume(traces.value(for: 1, make: { () throws(Never) -> Int in 1 }))
            }
            Self.record("__CacheTraces.counted", expected: 0) { Benchmark.consume(traces.counted) }
        }

        @Test
        func `Cache.Versioned makes no allocation on stored keys`() {
            var versioned = Cache<Int, Int>.Versioned<Int>(capacity: Cardinal(UInt(8)))
            versioned.keep(1, for: 1, at: 1)
            Self.record("__CacheVersioned.value(for:at:)", expected: 0) {
                Benchmark.consume(versioned.value(for: 1, at: 1))
            }
            Self.record("__CacheVersioned.keep(_:for:at:)", expected: 0) { versioned.keep(1, for: 1, at: 1) }
            Self.record("__CacheVersioned.count", expected: 0) { Benchmark.consume(versioned.count) }
            Self.record("__CacheVersioned.version", expected: 0) { Benchmark.consume(versioned.version) }
        }

        @Test
        func `Cache.init() makes at most one allocation`() {
            Self.record("Cache.init()", expected: 1) { Benchmark.consume(Cache<Int, Int>()) }
        }

        #if canImport(Effect)
            @Test
            func `Cache.Evict makes no allocation`() {
                let evict = Cache<Int, Int>.Evict(key: 1, value: 1, reason: .explicit)
                Self.record("Cache.Evict.init(key:value:reason:)", expected: 0) {
                    Benchmark.consume(Cache<Int, Int>.Evict(key: 1, value: 1, reason: .explicit))
                }
                Self.record("Cache.Evict.arguments", expected: 0) { Benchmark.consume(evict.arguments) }
            }
        #endif
    }
#endif
