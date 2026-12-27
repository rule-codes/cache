import Cache
import Cardinal
import Testing

@Suite struct `Cache.Versioned Tests` {
    @Test func `a value is found at the version it was kept at and at no other`() {
        var cache = Cache<String, Int>.Versioned<Int>(capacity: 4)
        cache.keep(1, for: "a", at: 7)
        #expect(cache.value(for: "a", at: 7) == 1)
        #expect(cache.value(for: "a", at: 8) == nil)
        #expect(cache.value(for: "a", at: 6) == nil)
        #expect(cache.version == 7)
    }

    @Test func `keeping at a newer version forgets every entry of the older one`() {
        var cache = Cache<String, Int>.Versioned<Int>(capacity: 4)
        cache.keep(1, for: "a", at: 1)
        cache.keep(2, for: "b", at: 1)
        cache.keep(3, for: "c", at: 2)
        #expect(cache.count == 1)
        #expect(cache.value(for: "c", at: 2) == 3)
        #expect(cache.version == 2)
    }

    @Test func `a value of an older version is never kept over a newer one`() {
        var cache = Cache<String, Int>.Versioned<Int>(capacity: 4)
        cache.keep(2, for: "a", at: 2)
        cache.keep(1, for: "a", at: 1)
        cache.keep(1, for: "b", at: 1)
        #expect(cache.value(for: "a", at: 2) == 2)
        #expect(cache.count == 1)
        #expect(cache.version == 2)
    }

    @Test func `a new key at capacity forgets every entry and starts again`() {
        var cache = Cache<String, Int>.Versioned<Int>(capacity: 2)
        cache.keep(1, for: "a", at: 1)
        cache.keep(2, for: "b", at: 1)
        cache.keep(3, for: "c", at: 1)
        #expect(cache.count == 1)
        #expect(cache.value(for: "a", at: 1) == nil)
        #expect(cache.value(for: "c", at: 1) == 3)
    }

    @Test func `replacing a held key at capacity forgets nothing`() {
        var cache = Cache<String, Int>.Versioned<Int>(capacity: 2)
        cache.keep(1, for: "a", at: 1)
        cache.keep(2, for: "b", at: 1)
        cache.keep(9, for: "a", at: 1)
        #expect(cache.count == 2)
        #expect(cache.value(for: "a", at: 1) == 9)
        #expect(cache.value(for: "b", at: 1) == 2)
    }

    @Test func `a capacity of zero holds nothing and still follows the version`() {
        var cache = Cache<String, Int>.Versioned<Int>(capacity: 0)
        cache.keep(1, for: "a", at: 3)
        #expect(cache.count == 0)
        #expect(cache.value(for: "a", at: 3) == nil)
        #expect(cache.version == 3)
    }
}
