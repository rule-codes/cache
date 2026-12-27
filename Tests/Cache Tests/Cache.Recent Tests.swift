import Cache
import Cardinal
import Testing

@Suite struct `Cache.Recent Tests` {
    struct Model {
        var entries: [(key: Int, value: Int, cost: Int)] = []
        var limit = Cache<Int, Int>.Recent.Limit()

        var cost: Int { entries.reduce(0) { $0 + $1.cost } }

        mutating func settle() {
            while !entries.isEmpty, exceeds { entries.removeFirst() }
        }

        var exceeds: Bool {
            if let count = limit.count, entries.count > Int(clamping: count) { return true }
            if let bound = limit.cost, cost > bound.rawValue { return true }
            return false
        }

        mutating func take(_ key: Int) -> (key: Int, value: Int, cost: Int)? {
            entries.firstIndex { $0.key == key }.map { entries.remove(at: $0) }
        }

        mutating func value(_ key: Int) -> Int? {
            guard let entry = take(key) else { return nil }
            entries.append(entry)
            return entry.value
        }

        mutating func insert(_ value: Int, _ key: Int, _ cost: Int) {
            _ = take(key)
            entries.append((key, value, cost))
            settle()
        }

        mutating func remove(_ key: Int) -> Int? {
            let entry = take(key)
            settle()
            return entry?.value
        }
    }

    struct Seeded: RandomNumberGenerator {
        var state: UInt64

        mutating func next() -> UInt64 {
            state &+= 0x9E37_79B9_7F4A_7C15
            var mixed = state
            mixed = (mixed ^ (mixed >> 30)) &* 0xBF58_476D_1CE4_E5B9
            mixed = (mixed ^ (mixed >> 27)) &* 0x94D0_49BB_1331_11EB
            return mixed ^ (mixed >> 31)
        }
    }

    static func keys<Value>(_ recent: Cache<Int, Value>.Recent) -> [Int] { recent.map(\.key) }

    @Test(arguments: 0..<40 as Range<UInt64>)
    func `every run of steps agrees with a plain list`(seed: UInt64) {
        var random = Seeded(state: seed)
        var recent = Cache<Int, Int>.Recent()
        var model = Model()
        for step in 0..<500 {
            let key = Int.random(in: 0..<24, using: &random)
            switch Int.random(in: 0..<20, using: &random) {
            case 0..<9:
                let cost = Int.random(in: -3...9, using: &random)
                recent.insert(step, forKey: key, cost: .init(clamping: cost))
                model.insert(step, key, cost)

            case 9..<14:
                #expect(recent.value(forKey: key) == model.value(key))

            case 14..<16:
                #expect(recent.contains(key) == model.entries.contains { $0.key == key })

            case 16..<18:
                #expect(recent.removeValue(forKey: key) == model.remove(key))

            case 18:
                let count = Bool.random(using: &random) ? Cardinal(UInt.random(in: 0...16, using: &random)) : nil
                let cost = Bool.random(using: &random) ? Int.random(in: 0...60, using: &random) : nil
                model.limit = .init(count: count, cost: cost.map { .init(clamping: $0) })
                recent.limit = model.limit
                model.settle()

            default:
                guard Int.random(in: 0..<8, using: &random) == 0 else { continue }
                recent.removeAll()
                model.entries = []
            }
            #expect(recent.map(\.key) == model.entries.map(\.key))
            #expect(recent.map(\.value) == model.entries.map(\.value))
            #expect(recent.count == model.entries.count)
            #expect(recent.isEmpty == model.entries.isEmpty)
            #expect(Int(recent.cost) == model.cost)
        }
    }

    @Test func `a read renews an entry and a presence check does not`() {
        var recent = Cache<Int, String>.Recent(limit: .init(count: 2))
        recent.insert("a", forKey: 1)
        recent.insert("b", forKey: 2)
        #expect(recent.contains(1))
        #expect(Self.keys(recent) == [1, 2])
        #expect(recent.value(forKey: 1) == "a")
        #expect(Self.keys(recent) == [2, 1])
        recent.insert("c", forKey: 3)
        #expect(Self.keys(recent) == [1, 3])
    }

    @Test func `a limit lowered below the count puts out the longest unused at once`() {
        var recent = Cache<Int, Int>.Recent()
        for key in 0..<6 { recent.insert(key, forKey: key, cost: 2) }
        recent.limit.count = 4
        #expect(Self.keys(recent) == [2, 3, 4, 5])
        recent.limit.cost = 5
        #expect(Self.keys(recent) == [4, 5])
        #expect(recent.cost == 4)
        recent.limit = .init()
        #expect(Self.keys(recent) == [4, 5])
    }

    @Test func `an entry above the whole cost limit puts out every entry and itself`() {
        var recent = Cache<Int, Int>.Recent(limit: .init(cost: 10))
        recent.insert(1, forKey: 1, cost: 4)
        recent.insert(2, forKey: 2, cost: 11)
        #expect(recent.isEmpty)
        #expect(recent.cost == .zero)
        recent.insert(3, forKey: 3, cost: 10)
        #expect(Self.keys(recent) == [3])
    }

    @Test func `replacing a value counts its new cost only and renews it`() {
        var recent = Cache<Int, Int>.Recent(limit: .init(cost: 10))
        recent.insert(1, forKey: 1, cost: 6)
        recent.insert(2, forKey: 2, cost: 3)
        recent.insert(10, forKey: 1, cost: 2)
        #expect(recent.cost == 5)
        #expect(Self.keys(recent) == [2, 1])
        recent.insert(11, forKey: 1, cost: 8)
        #expect(Self.keys(recent) == [1])
        #expect(recent.value(forKey: 1) == 11)
    }

    @Test func `a count limit of zero holds nothing`() {
        var recent = Cache<Int, Int>.Recent(limit: .init(count: 0))
        recent.insert(1, forKey: 1)
        #expect(recent.isEmpty)
        #expect(recent.value(forKey: 1) == nil)
    }

    @Test func `a cost limit of zero holds only what costs nothing`() {
        var recent = Cache<Int, Int>.Recent(limit: .init(cost: 0))
        recent.insert(1, forKey: 1)
        recent.insert(2, forKey: 2)
        #expect(recent.count == 2)
        recent.insert(3, forKey: 3, cost: 1)
        #expect(recent.isEmpty)
    }

    @Test func `costs beyond the largest number do not trap`() {
        var recent = Cache<Int, Int>.Recent()
        recent.insert(1, forKey: 1, cost: .init(clamping: Int.max))
        recent.insert(2, forKey: 2, cost: .init(clamping: Int.max))
        #expect(recent.cost == .init(clamping: Int.max))
        recent.limit.cost = .init(clamping: Int.max)
        #expect(Self.keys(recent) == [2])
    }

    @Test func `removing an entry of negative cost settles the limit again`() {
        var recent = Cache<Int, Int>.Recent(limit: .init(cost: 5))
        recent.insert(1, forKey: 1, cost: -4)
        recent.insert(2, forKey: 2, cost: 4)
        recent.insert(3, forKey: 3, cost: 4)
        #expect(recent.count == 3)
        #expect(recent.removeValue(forKey: 1) == 1)
        #expect(Self.keys(recent) == [3])
    }

    @Test func `values need not be Sendable and are let go when put out`() {
        final class Held {}
        var recent = __CacheRecent<Int, Held>(limit: .init(count: 1))
        weak var first: Held?
        do {
            let held = Held()
            first = held
            recent.insert(held, forKey: 1)
        }
        #expect(first != nil)
        recent.insert(Held(), forKey: 2)
        #expect(first == nil)
        #expect(recent.contains(2))
    }

    @Test func `a copy is a value of its own`() {
        var recent = Cache<Int, Int>.Recent()
        recent.insert(1, forKey: 1)
        recent.insert(2, forKey: 2)
        var copy = recent
        #expect(copy == recent)
        _ = copy.value(forKey: 1)
        #expect(copy != recent)
        #expect(Self.keys(recent) == [1, 2])
        #expect(Self.keys(copy) == [2, 1])
        copy.removeAll()
        #expect(recent.count == 2)
    }

    @Test func `keys gives each key held once, renews none and stays as it was taken`() {
        var recent = Cache<Int, Int>.Recent(limit: .init(count: 3))
        #expect(recent.keys.isEmpty)
        for key in 0..<5 { recent.insert(key, forKey: key) }
        let keys = recent.keys
        #expect(keys.sorted() == [2, 3, 4])
        #expect(Self.keys(recent) == [2, 3, 4])
        recent.removeAll()
        #expect(keys.count == 3)
        #expect(recent.keys.isEmpty)
    }

    @Test func `costs order by their amount`() {
        let costs: [Cache<Int, Int>.Recent.Cost] = [3, -1, 2]
        #expect(costs.sorted() == [-1, 2, 3])
    }

    @Test func `equality sees the limit, the values and their costs`() {
        func recent(_ value: Int, cost: Cache<Int, Int>.Recent.Cost, count: Cardinal? = nil) -> Cache<Int, Int>.Recent {
            var recent = Cache<Int, Int>.Recent(limit: .init(count: count))
            recent.insert(value, forKey: 1, cost: cost)
            return recent
        }
        #expect(recent(1, cost: 2) == recent(1, cost: 2))
        #expect(recent(1, cost: 2) != recent(2, cost: 2))
        #expect(recent(1, cost: 2) != recent(1, cost: 3))
        #expect(recent(1, cost: 2) != recent(1, cost: 2, count: 4))
        #expect(recent(1, cost: 2) != Cache<Int, Int>.Recent())
    }

    @Test func `a cost limit below zero holds nothing`() {
        var recent = Cache<Int, Int>.Recent(limit: .init(cost: -1))
        recent.insert(1, forKey: 1)
        #expect(recent.isEmpty)
        recent.insert(2, forKey: 2, cost: -5)
        #expect(Self.keys(recent) == [2])
    }

    @Test func `a key that does not equal itself is put out like any other`() {
        var recent = Cache<Double, Int>.Recent(limit: .init(count: 1))
        recent.insert(1, forKey: .nan)
        recent.insert(2, forKey: .nan)
        #expect(recent.count == 1)
        #expect(recent.map(\.value) == [2])
        recent.insert(3, forKey: 1)
        #expect(recent.count == 1)
        #expect(recent.value(forKey: 1) == 3)
    }

    @Test func `the lowest and the highest costs add up exactly`() {
        var recent = Cache<Int, Int>.Recent()
        for key in 0..<3 { recent.insert(key, forKey: key, cost: .init(clamping: Int.min)) }
        #expect(recent.cost == .init(clamping: Int.min))
        for key in 3..<6 { recent.insert(key, forKey: key, cost: .init(clamping: Int.max)) }
        #expect(recent.cost == -3)
        recent.insert(0, forKey: 0, cost: 0)
        #expect(recent.cost == .init(clamping: Int.max - 2))
    }

    @Test func `a cost beyond the largest or the lowest number stops there`() {
        #expect(Cache<Int, Int>.Recent.Cost(clamping: UInt.max) == .init(clamping: Int.max))
        #expect(Cache<Int, Int>.Recent.Cost(clamping: Int128.min).rawValue == .min)
        #expect(Cache<Int, Int>.Recent.Cost(clamping: 7) == 7)
    }
}
