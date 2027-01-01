import Cardinal
import Standard_Library_Extensions_Test_Support
import Testing

@testable import Cache

@Suite
struct `Cache.Bounded Tests` {
    @Suite struct Unit {}
    @Suite struct `Edge Case` {}
    @Suite struct Integration {}

    @Test
    func `insert then value returns the value`() {
        var cache = Cache<String, Int>.Bounded(capacity: 4)
        cache.insert(42, forKey: "answer")

        #expect(cache.value(forKey: "answer") == 42)
        #expect(cache.count == 1)
        #expect(cache.isEmpty == false)
    }

    @Test
    func `value for a missing key returns nil`() {
        let cache = Cache<String, Int>.Bounded(capacity: 4)

        #expect(cache.value(forKey: "missing") == nil)
        #expect(cache.isEmpty)
    }

    @Test
    func `insert beyond capacity evicts the oldest entry`() {
        var cache = Cache<String, Int>.Bounded(capacity: 2)
        cache.insert(1, forKey: "a")
        cache.insert(2, forKey: "b")
        cache.insert(3, forKey: "c")

        #expect(cache.value(forKey: "a") == nil)
        #expect(cache.value(forKey: "b") == 2)
        #expect(cache.value(forKey: "c") == 3)
        #expect(cache.count == 2)
    }

    @Test
    func `count never exceeds capacity`() {
        var cache = Cache<Int, Int>.Bounded(capacity: 3)
        for i in (0..<10) {
            cache.insert(i, forKey: i)
            #expect(cache.count <= 3)
        }
        #expect(cache.count == 3)

        #expect(cache.value(forKey: 7) == 7)
        #expect(cache.value(forKey: 8) == 8)
        #expect(cache.value(forKey: 9) == 9)
        #expect(cache.value(forKey: 6) == nil)
    }

    @Test
    func `capacity one always keeps the newest entry`() {
        var cache = Cache<String, Int>.Bounded(capacity: 1)
        cache.insert(1, forKey: "a")
        cache.insert(2, forKey: "b")

        #expect(cache.value(forKey: "a") == nil)
        #expect(cache.value(forKey: "b") == 2)
        #expect(cache.count == 1)
    }

    @Test
    func `replacing an existing key does not evict and does not grow`() {
        var cache = Cache<String, Int>.Bounded(capacity: 2)
        cache.insert(1, forKey: "a")
        cache.insert(2, forKey: "b")
        cache.insert(10, forKey: "a")

        #expect(cache.count == 2)
        #expect(cache.value(forKey: "a") == 10)
        #expect(cache.value(forKey: "b") == 2)
    }

    @Test
    func `replacement keeps the original insertion-order position`() {
        var cache = Cache<String, Int>.Bounded(capacity: 2)
        cache.insert(1, forKey: "a")
        cache.insert(2, forKey: "b")
        cache.insert(10, forKey: "a")
        cache.insert(3, forKey: "c")

        #expect(cache.value(forKey: "a") == nil)
        #expect(cache.value(forKey: "b") == 2)
        #expect(cache.value(forKey: "c") == 3)
    }

    @Test
    func `removeValue returns the removed value and frees a slot`() {
        var cache = Cache<String, Int>.Bounded(capacity: 2)
        cache.insert(1, forKey: "a")
        cache.insert(2, forKey: "b")

        #expect(cache.removeValue(forKey: "b") == 2)
        #expect(cache.count == 1)

        cache.insert(3, forKey: "c")
        #expect(cache.value(forKey: "a") == 1)
        #expect(cache.value(forKey: "c") == 3)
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
        #expect(cache.value(forKey: "a") == nil)

        cache.insert(3, forKey: "c")
        #expect(cache.value(forKey: "c") == 3)
    }

    @Test
    func `filter retains only matching entries`() {
        var cache = Cache<String, Int>.Bounded(capacity: 4)
        cache.insert(1, forKey: "a")
        cache.insert(2, forKey: "b")
        cache.insert(3, forKey: "c")

        cache.filter { _, value in value % 2 == 1 }

        #expect(cache.value(forKey: "a") == 1)
        #expect(cache.value(forKey: "b") == nil)
        #expect(cache.value(forKey: "c") == 3)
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

        #expect(cache.value(forKey: "b") == nil)
        #expect(cache.value(forKey: "c") == 3)
        #expect(cache.value(forKey: "d") == 4)
        #expect(cache.value(forKey: "e") == 5)
        #expect(cache.count == 3)
    }

    @Test
    func `filter that keeps everything changes nothing`() {
        var cache = Cache<String, Int>.Bounded(capacity: 2)
        cache.insert(1, forKey: "a")
        cache.insert(2, forKey: "b")

        cache.filter { _, _ in true }

        #expect(cache.count == 2)
        #expect(cache.value(forKey: "a") == 1)
        #expect(cache.value(forKey: "b") == 2)
    }

    @Test
    func `a capacity of zero holds nothing`() {
        var cache = Cache<String, Int>.Bounded(capacity: 0)
        cache.insert(1, forKey: "a")
        cache.insert(2, forKey: "b")

        #expect(cache.isEmpty)
        #expect(cache.value(forKey: "b") == nil)
    }

    @Test
    func `a removed key no longer takes a turn in the eviction order`() {
        var cache = Cache<String, Int>.Bounded(capacity: 2)
        cache.insert(1, forKey: "a")
        cache.insert(2, forKey: "b")
        cache.removeValue(forKey: "a")
        cache.insert(3, forKey: "c")
        cache.insert(4, forKey: "d")

        #expect(cache.count == 2)
        #expect(cache.value(forKey: "b") == nil)
        #expect(cache.value(forKey: "c") == 3)
        #expect(cache.value(forKey: "d") == 4)
    }

    @Test
    func `the eviction order starts anew after removeAll`() {
        var cache = Cache<String, Int>.Bounded(capacity: 2)
        cache.insert(1, forKey: "a")
        cache.insert(2, forKey: "b")
        cache.removeAll()
        for (value, key) in ["c", "d", "e"].enumerated() { cache.insert(value, forKey: key) }

        #expect(cache.count == 2)
        #expect(cache.value(forKey: "c") == nil)
        #expect(cache.value(forKey: "e") == 2)
    }

    @Test
    func `a key that filter put out no longer takes a turn in the eviction order`() {
        var cache = Cache<String, Int>.Bounded(capacity: 2)
        cache.insert(1, forKey: "a")
        cache.insert(2, forKey: "b")
        cache.filter { key, _ in key == "b" }
        for (value, key) in ["c", "d"].enumerated() { cache.insert(value, forKey: key) }

        #expect(cache.count == 2)
        #expect(cache.value(forKey: "b") == nil)
        #expect(cache.value(forKey: "c") == 0)
        #expect(cache.value(forKey: "d") == 1)
    }

    @Test
    func `a copy is a value of its own`() {
        var cache = Cache<String, Int>.Bounded(capacity: 2)
        cache.insert(1, forKey: "a")

        var copy = cache
        copy.insert(2, forKey: "b")
        copy.removeValue(forKey: "a")

        #expect(cache.value(forKey: "a") == 1)
        #expect(cache.count == 1)
        #expect(copy.value(forKey: "a") == nil)
        #expect(copy.value(forKey: "b") == 2)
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

        #expect(cache.value(forKey: Box(1)) == nil)
        #expect(cache.value(forKey: Box(2))?.number == 20)
    }

    @Test(.hang)
    func `an actor owns one and tasks share it through the actor`() async {
        actor Owner {
            var cache = Cache<Int, Int>.Bounded(capacity: 8)
            func insert(_ entries: [(key: Int, value: Int)]) {
                for element in entries { cache.insert(element.value, forKey: element.key) }
            }
            var count: Int { cache.count }
        }
        let owner = Owner()

        await withTaskGroup(of: Void.self) { group in
            for worker in (0..<16) {
                group.addTask {
                    await owner.insert((0..<50).map { (key: worker * 1000 + $0, value: $0) })
                }
            }
        }

        #expect(await owner.count == 8)
    }
}
