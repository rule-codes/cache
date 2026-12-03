import Testing

@testable import Cache

@Suite
struct `Cache.Bounded Tests` {
    @Suite struct Unit {}
    @Suite struct `Edge Case` {}
    @Suite struct Integration {}

    @Test
    func `insert then getValue returns the value`() {
        var cache = Cache<String, Int>.Bounded(capacity: 4)
        cache.insert(42, forKey: "answer")

        #expect(cache.getValue(forKey: "answer") == 42)
        #expect(cache.count == 1)
        #expect(cache.isEmpty == false)
    }

    @Test
    func `getValue for a missing key returns nil`() {
        let cache = Cache<String, Int>.Bounded(capacity: 4)

        #expect(cache.getValue(forKey: "missing") == nil)
        #expect(cache.isEmpty)
    }

    @Test
    func `insert beyond capacity evicts the oldest entry`() {
        var cache = Cache<String, Int>.Bounded(capacity: 2)
        cache.insert(1, forKey: "a")
        cache.insert(2, forKey: "b")
        cache.insert(3, forKey: "c")

        #expect(cache.getValue(forKey: "a") == nil)
        #expect(cache.getValue(forKey: "b") == 2)
        #expect(cache.getValue(forKey: "c") == 3)
        #expect(cache.count == 2)
    }

    @Test
    func `count never exceeds capacity`() {
        var cache = Cache<Int, Int>.Bounded(capacity: 3)
        (0..<10).forEach { i in
            cache.insert(i, forKey: i)
            #expect(cache.count <= 3)
        }
        #expect(cache.count == 3)

        #expect(cache.getValue(forKey: 7) == 7)
        #expect(cache.getValue(forKey: 8) == 8)
        #expect(cache.getValue(forKey: 9) == 9)
        #expect(cache.getValue(forKey: 6) == nil)
    }

    @Test
    func `capacity one always keeps the newest entry`() {
        var cache = Cache<String, Int>.Bounded(capacity: 1)
        cache.insert(1, forKey: "a")
        cache.insert(2, forKey: "b")

        #expect(cache.getValue(forKey: "a") == nil)
        #expect(cache.getValue(forKey: "b") == 2)
        #expect(cache.count == 1)
    }

    @Test
    func `replacing an existing key does not evict and does not grow`() {
        var cache = Cache<String, Int>.Bounded(capacity: 2)
        cache.insert(1, forKey: "a")
        cache.insert(2, forKey: "b")
        cache.insert(10, forKey: "a")

        #expect(cache.count == 2)
        #expect(cache.getValue(forKey: "a") == 10)
        #expect(cache.getValue(forKey: "b") == 2)
    }

    @Test
    func `replacement keeps the original insertion-order position`() {
        var cache = Cache<String, Int>.Bounded(capacity: 2)
        cache.insert(1, forKey: "a")
        cache.insert(2, forKey: "b")
        cache.insert(10, forKey: "a")
        cache.insert(3, forKey: "c")

        #expect(cache.getValue(forKey: "a") == nil)
        #expect(cache.getValue(forKey: "b") == 2)
        #expect(cache.getValue(forKey: "c") == 3)
    }

    @Test
    func `removeValue returns the removed value and frees a slot`() {
        var cache = Cache<String, Int>.Bounded(capacity: 2)
        cache.insert(1, forKey: "a")
        cache.insert(2, forKey: "b")

        #expect(cache.removeValue(forKey: "b") == 2)
        #expect(cache.count == 1)

        cache.insert(3, forKey: "c")
        #expect(cache.getValue(forKey: "a") == 1)
        #expect(cache.getValue(forKey: "c") == 3)
        #expect(cache.count == 2)
    }

    @Test
    func `removeValue for a missing key returns nil`() {
        var cache = Cache<String, Int>.Bounded(capacity: 2)
        cache.insert(1, forKey: "a")

        #expect(cache.removeValue(forKey: "missing") == nil)
        #expect(cache.count == 1)
    }

    @Test
    func `removeAll empties the cache`() {
        var cache = Cache<String, Int>.Bounded(capacity: 3)
        cache.insert(1, forKey: "a")
        cache.insert(2, forKey: "b")

        cache.removeAll()

        #expect(cache.isEmpty)
        #expect(cache.count == 0)
        #expect(cache.getValue(forKey: "a") == nil)

        cache.insert(3, forKey: "c")
        #expect(cache.getValue(forKey: "c") == 3)
    }

    @Test
    func `filter retains only matching entries`() {
        var cache = Cache<String, Int>.Bounded(capacity: 4)
        cache.insert(1, forKey: "a")
        cache.insert(2, forKey: "b")
        cache.insert(3, forKey: "c")

        cache.filter { _, value in value % 2 == 1 }

        #expect(cache.getValue(forKey: "a") == 1)
        #expect(cache.getValue(forKey: "b") == nil)
        #expect(cache.getValue(forKey: "c") == 3)
        #expect(cache.count == 2)
    }

    @Test
    func `filter preserves eviction order of retained entries`() {
        var cache = Cache<String, Int>.Bounded(capacity: 3)
        cache.insert(1, forKey: "a")
        cache.insert(2, forKey: "b")
        cache.insert(3, forKey: "c")

        cache.filter { key, _ in key != "a" }
        cache.insert(4, forKey: "d")
        cache.insert(5, forKey: "e")

        #expect(cache.getValue(forKey: "b") == nil)
        #expect(cache.getValue(forKey: "c") == 3)
        #expect(cache.getValue(forKey: "d") == 4)
        #expect(cache.getValue(forKey: "e") == 5)
        #expect(cache.count == 3)
    }

    @Test
    func `filter that keeps everything changes nothing`() {
        var cache = Cache<String, Int>.Bounded(capacity: 2)
        cache.insert(1, forKey: "a")
        cache.insert(2, forKey: "b")

        cache.filter { _, _ in true }

        #expect(cache.count == 2)
        #expect(cache.getValue(forKey: "a") == 1)
        #expect(cache.getValue(forKey: "b") == 2)
    }

    @Test
    func `zero capacity traps`() async {
        await #expect(processExitsWith: .failure) {
            _ = Cache<String, Int>.Bounded(capacity: 0)
        }
    }

    @Test
    func `negative capacity traps`() async {
        await #expect(processExitsWith: .failure) {
            _ = Cache<String, Int>.Bounded(capacity: -1)
        }
    }

    @Test
    func `a copy is a value of its own`() {
        var cache = Cache<String, Int>.Bounded(capacity: 2)
        cache.insert(1, forKey: "a")

        var copy = cache
        copy.insert(2, forKey: "b")
        copy.removeValue(forKey: "a")

        #expect(cache.getValue(forKey: "a") == 1)
        #expect(cache.count == 1)
        #expect(copy.getValue(forKey: "a") == nil)
        #expect(copy.getValue(forKey: "b") == 2)
    }

    @Test
    func `keys and values need not be Sendable`() {
        final class Box: Hashable {
            let number: Int
            init(_ number: Int) { self.number = number }
            static func == (lhs: Box, rhs: Box) -> Bool { lhs.number == rhs.number }
            func hash(into hasher: inout Hasher) { hasher.combine(number) }
        }
        var cache = __CacheBounded<Box, Box>(capacity: 1)
        cache.insert(Box(10), forKey: Box(1))
        cache.insert(Box(20), forKey: Box(2))

        #expect(cache.getValue(forKey: Box(1)) == nil)
        #expect(cache.getValue(forKey: Box(2))?.number == 20)
    }

    @Test
    func `an actor owns one and tasks share it through the actor`() async {
        actor Owner {
            var cache = Cache<Int, Int>.Bounded(capacity: 8)
            func insert(_ value: Int, forKey key: Int) { cache.insert(value, forKey: key) }
            var count: Int { cache.count }
        }
        let owner = Owner()

        await withTaskGroup(of: Void.self) { group in
            for worker in 0..<16 {
                group.addTask {
                    for iteration in 0..<50 {
                        await owner.insert(iteration, forKey: worker * 1000 + iteration)
                    }
                }
            }
        }

        #expect(await owner.count == 8)
    }
}
