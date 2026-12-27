import Cache
import Cardinal
import Testing

@Suite struct `Cache.Spans Tests` {
    @Test func `a kept value is found again`() {
        var spans = Cache<Int, String>.Spans(capacity: 2)
        spans.keep("a", for: 1)
        #expect(spans.value(for: 1) == "a")
        #expect(spans.value(for: 2) == nil)
    }

    @Test func `an entry not used for a whole span is forgotten`() {
        var spans = Cache<Int, String>.Spans(capacity: 2)
        spans.keep("a", for: 1)
        spans.keep("b", for: 2)
        spans.keep("c", for: 3)
        spans.keep("d", for: 4)
        spans.keep("e", for: 5)
        #expect(!spans.contains(1))
        #expect(!spans.contains(2))
        #expect(spans.value(for: 3) == "c")
        #expect(spans.count == 3)
    }

    @Test func `a turn starts a span before this one is full and gives back what was not used in it`() {
        var spans = Cache<Int, String>.Spans(capacity: 8)
        spans.keep("a", for: 1)
        #expect(spans.turn().isEmpty)
        spans.keep("b", for: 2)
        #expect(spans.turn() == [1: "a"])
        #expect(spans.contains(2))
    }

    @Test func `reading an entry of the span before carries it into this one`() {
        var spans = Cache<Int, String>.Spans(capacity: 2)
        spans.keep("a", for: 1)
        spans.keep("b", for: 2)
        spans.keep("c", for: 3)
        #expect(spans.value(for: 1) == "a")
        spans.keep("d", for: 4)
        #expect(spans.contains(1))
        #expect(!spans.contains(2))
    }

    @Test func `replacing a key this span holds does not start a span`() {
        var spans = Cache<Int, String>.Spans(capacity: 1)
        spans.keep("a", for: 1)
        spans.keep("b", for: 1)
        #expect(spans.value(for: 1) == "b")
        #expect(spans.count == 1)
    }

    @Test func `removing every entry leaves the spans equal to new ones`() {
        var spans = Cache<Int, String>.Spans(capacity: 2)
        spans.keep("a", for: 1)
        spans.keep("b", for: 2)
        spans.keep("c", for: 3)
        spans.keep("d", for: 2)
        spans.removeAll()
        #expect(spans.count == 0)
        #expect(spans.value(for: 1) == nil)
        #expect(spans == Cache<Int, String>.Spans(capacity: 2))
    }

    @Test func `spans are equal when both spans hold the same values at the same cost`() {
        func spans(_ value: String, cost: Cardinal, turned: Bool) -> Cache<Int, String>.Spans {
            var spans = Cache<Int, String>.Spans(capacity: 8)
            spans.keep(value, for: 1, cost: cost)
            if turned { spans.turn() }
            return spans
        }
        #expect(spans("a", cost: 2, turned: false) == spans("a", cost: 2, turned: false))
        #expect(spans("a", cost: 2, turned: true) == spans("a", cost: 2, turned: true))
        #expect(spans("a", cost: 2, turned: false) != spans("b", cost: 2, turned: false))
        #expect(spans("a", cost: 2, turned: false) != spans("a", cost: 3, turned: false))
        #expect(spans("a", cost: 2, turned: true) != spans("a", cost: 3, turned: true))
        #expect(spans("a", cost: 2, turned: false) != spans("a", cost: 2, turned: true))
    }

    @Test func `make runs only when no span holds the key`() {
        var spans = Cache<Int, Int>.Spans(capacity: 4)
        var made = 0
        for _ in 0..<3 {
            _ = spans.value(for: 7) {
                made += 1
                return 49
            }
        }
        #expect(made == 1)
        #expect(spans.value(for: 7) == 49)
    }

    @Test func `a value that is not Sendable is kept under the plain name`() {
        final class Held {
            let name: String

            init(_ name: String) {
                self.name = name
            }
        }
        var spans = __CacheSpans<Int, Held>(capacity: 2)
        spans.keep(Held("a"), for: 1)
        #expect(spans.value(for: 1)?.name == "a")
    }

    @Test func `a span holds its capacity in cost, and the span let go is given back`() {
        var spans = Cache<Int, String>.Spans(capacity: 10)
        #expect(spans.keep("a", for: 1, cost: 6).isEmpty)
        #expect(spans.keep("b", for: 2, cost: 6).isEmpty)
        #expect(spans.keep("c", for: 3, cost: 1).isEmpty)
        #expect(spans.value(for: 1) == "a")
        #expect(spans.keep("d", for: 4, cost: 5).isEmpty)
        #expect(spans.keep("e", for: 5) == [2: "b"])
        #expect(!spans.contains(2))
        #expect(spans.contains(1))
    }

    @Test func `a value of the span before that was replaced is given back when its span is let go`() {
        var third = Cache<Int, String>.Spans(capacity: 2)
        third.keep("a", for: 1)
        third.keep("x", for: 9)
        third.keep("b", for: 2)
        third.keep("A", for: 1)
        let released = third.keep("c", for: 3)
        #expect(released == [1: "a", 9: "x"])
        #expect(third.value(for: 1) == "A")
    }

    @Test func `with a capacity of zero every new key starts a span`() {
        var spans = Cache<Int, String>.Spans(capacity: 0)
        #expect(spans.keep("a", for: 1).isEmpty)
        #expect(spans.keep("b", for: 2).isEmpty)
        #expect(spans.keep("c", for: 3) == [1: "a"])
        #expect(spans.count == 2)
    }

    @Test func `costs beyond the largest number do not trap`() {
        let most = Cardinal(UInt.max)
        var spans = Cache<Int, String>.Spans(capacity: 10)
        spans.keep("a", for: 1, cost: 9)
        spans.keep("b", for: 2, cost: most)
        spans.keep("c", for: 3, cost: 9)
        #expect(spans.value(for: 2) == "b")
        spans.keep("d", for: 3, cost: most)
        #expect(spans.keep("e", for: 4) == [1: "a"])
        #expect(spans.value(for: 3) == "d")
        #expect(spans.value(for: 2) == "b")
        #expect(spans.keep("f", for: 5).isEmpty)
        #expect(spans.count == 4)
    }

    @Test func `a value carried into this span and then replaced is given back`() {
        var spans = Cache<Int, String>.Spans(capacity: 2)
        spans.keep("a", for: 1)
        spans.keep("x", for: 9)
        spans.keep("b", for: 2)
        #expect(spans.value(for: 1) == "a")
        spans.keep("A", for: 1)
        #expect(spans.keep("c", for: 3) == [1: "a", 9: "x"])
        #expect(spans.value(for: 1) == "A")
    }

    @Test func `count holds a key of both spans once`() {
        var spans = Cache<Int, String>.Spans(capacity: 3)
        for key in 1...3 { spans.keep("a", for: key) }
        spans.turn()
        #expect(spans.value(for: 1) == "a")
        #expect(spans.count == 3)
    }

    @Test func `spans of equal cost and different keys are not equal`() {
        var one = Cache<Int, String>.Spans(capacity: 8)
        one.keep("a", for: 1, cost: 2)
        var two = Cache<Int, String>.Spans(capacity: 8)
        two.keep("a", for: 1)
        two.keep("a", for: 2)
        #expect(one != two)
    }
}
