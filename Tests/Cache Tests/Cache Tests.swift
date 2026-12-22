import Async
import Async_Promise
import Synchronization
import Testing

@testable import Cache

private actor Outcome<Value: Sendable> {
    private var terminal: Terminal?
}

extension Outcome {
    enum Terminal {
        case succeeded(Value)
        case threw(any Swift::Error)
    }

    func record(_ outcome: Terminal) {
        terminal = outcome
    }

    var value: Terminal? { terminal }
}

@Suite
struct `Cache Tests` {
    @Suite struct Unit {}
    @Suite struct `Edge Case` {}
    @Suite struct Integration {}

    #if DEBUG
        private static func isComputing(
            in cache: Cache<String, Int>,
            for key: String
        ) -> Bool {
            cache._storage.withLock { state in
                guard let entry = state.entries[key],
                    case .computing = entry.state
                else {
                    return false
                }
                return true
            }
        }

        private static func waiter(
            in cache: Cache<String, Int>,
            for key: String
        ) async -> Task<Result<Int?, Cache<String, Int>.Error>, Never> {
            let enqueued = Async.Gate()
            cache.waiterEnqueued.withLock { $0.call = { _ = enqueued.open() } }
            let number = cache._storage.withLock { $0.begin(key) }
            let task = Task { await Self.wait(in: cache, for: key, number) }
            await enqueued.wait()
            return task
        }
    #endif

    private static func wait(
        in cache: Cache<String, Int>,
        for key: String,
        _ number: UInt64
    ) async -> Result<Int?, Cache<String, Int>.Error> {
        do throws(Cache<String, Int>.Error) {
            return .success(try await cache.waitForValue(of: key, number))
        } catch {
            return .failure(error)
        }
    }

    #if DEBUG
        @Test(.timeLimit(.minutes(1)))
        func `keeping a value resumes the waiters of a computation with it`() async throws {
            let cache = Cache<String, Int>()
            let waiter = await Self.waiter(in: cache, for: "record")
            #expect(cache.count == 1)
            #expect(!cache.contains(key: "record"))

            cache.keep(42, for: "record")

            #expect(try await waiter.value.get() == 42)
            #expect(cache.count == 1)
            #expect(cache.contains(key: "record"))
        }

        @Test(.timeLimit(.minutes(1)))
        func `removing a key that is computed cancels its waiters`() async {
            let cache = Cache<String, Int>()
            let waiter = await Self.waiter(in: cache, for: "record")

            #expect(cache.removeValue(for: "record") == nil)

            guard case .failure(.cancelled) = await waiter.value else {
                Issue.record("expected the waiter to be cancelled")
                return
            }
            #expect(cache.isEmpty)
        }

        @Test(.timeLimit(.minutes(1)))
        func `removing every entry cancels the waiters and forgets the ready values`() async {
            let cache = Cache<String, Int>()
            cache.keep(1, for: "ready")
            let waiter = await Self.waiter(in: cache, for: "record")

            cache.removeAll()

            guard case .failure(.cancelled) = await waiter.value else {
                Issue.record("expected the waiter to be cancelled")
                return
            }
            #expect(cache.isEmpty)
        }
    #endif

    @Test
    func `removing a key gives back its ready value once`() {
        let cache = Cache<String, Int>()
        cache.keep(42, for: "answer")
        #expect(cache.removeValue(for: "answer") == 42)
        #expect(cache.removeValue(for: "answer") == nil)
    }

    @Test(.timeLimit(.minutes(1)))
    func `a waiter that comes after its computation left asks again`() async throws {
        let cache = Cache<String, Int>()
        let number = cache._storage.withLock { $0.begin("record") }
        cache.removeAll()
        #expect(try await Self.wait(in: cache, for: "record", number).get() == nil)
    }

    @Test(.timeLimit(.minutes(1)))
    func `a waiter that comes after its computation finished gets the value`() async throws {
        let cache = Cache<String, Int>()
        cache.keep(42, for: "record")
        let number = try #require(cache._storage.withLock { $0.entries["record"]?.number })
        #expect(try await Self.wait(in: cache, for: "record", number).get() == 42)
    }

    @Test(.timeLimit(.minutes(1)))
    func `a waiter that is cancelled before it is queued throws cancelled`() async {
        let cache = Cache<String, Int>()
        let number = cache._storage.withLock { $0.begin("record") }
        let task = Task {
            unsafe withUnsafeCurrentTask { unsafe $0?.cancel() }
            return await Self.wait(in: cache, for: "record", number)
        }
        guard case .failure(.cancelled) = await task.value else {
            Issue.record("expected the waiter to be cancelled")
            return
        }
    }

    @Test
    func `false conditional removal preserves a ready value`() {
        let cache = Cache<String, Int>()
        cache.keep(42, for: "answer")

        let removed = cache.removeValue(for: "answer") { $0 != 42 }

        #expect(removed == nil)
        #expect(cache.cached(for: "answer") == 42)
    }

    @Test
    func `true conditional removal removes a ready value`() {
        let cache = Cache<String, Int>()
        cache.keep(42, for: "answer")

        let removed = cache.removeValue(for: "answer") { $0 == 42 }

        #expect(removed == 42)
        #expect(cache.cached(for: "answer") == nil)
    }

    @Test
    func `a conditional removal predicate can read the same cache`() {
        let cache = Cache<String, Int>()
        cache.keep(42, for: "answer")

        let removed = cache.removeValue(for: "answer") { value in
            cache.cached(for: "answer") == value
        }

        #expect(removed == 42)
        #expect(cache.cached(for: "answer") == nil)
    }

    #if DEBUG
        @Test(.timeLimit(.minutes(1)))
        func `two expired readers preserve and join a replacement computation`() async throws {
            let cache = Cache<String, Int>()
            let producerStarted = Async.Gate()
            let releaseProducer = Async.Gate()
            let waiterEnqueued = Async.Gate()
            cache.keep(0, for: "record")

            let firstRemoval = cache.removeValue(for: "record") { $0 == 0 }
            #expect(firstRemoval == 0)

            let producer = Task {
                try await cache.value(for: "record") {
                    _ = producerStarted.open()
                    await releaseProducer.wait()
                    return 42
                }
            }
            await producerStarted.wait()

            let secondRemoval = cache.removeValue(for: "record") { _ in true }
            #expect(secondRemoval == nil)

            cache.waiterEnqueued.withLock { $0.call = { _ = waiterEnqueued.open() } }
            let waiter = Task {
                try await cache.value(for: "record") { -1 }
            }
            await waiterEnqueued.wait()
            #expect(Self.isComputing(in: cache, for: "record"))

            _ = releaseProducer.open()

            #expect(try await producer.value == 42)
            #expect(try await waiter.value == 42)
            #expect(cache.cached(for: "record") == 42)
        }
    #endif

    #if DEBUG

        @Test(.timeLimit(.minutes(1)))
        func `cancelling a waiter while compute is stuck resumes it promptly`() async throws {
            let cache = Cache<String, Int>()
            let producerStarted = Async.Gate()
            let releaseProducer = Async.Gate()
            let waiterOutcome = Outcome<Int>()
            let waiterEnqueued = Async.Gate()
            let waiterCompleted = Async.Gate()

            let producer = Task {
                do throws(Cache<String, Int>.Error) {
                    _ = try await cache.value(for: "stuck") {
                        _ = producerStarted.open()
                        await releaseProducer.wait()
                        return 0
                    }
                } catch {

                }
            }

            await producerStarted.wait()

            cache.waiterEnqueued.withLock { $0.call = { _ = waiterEnqueued.open() } }
            let waiter = Task {
                let outcome: Outcome<Int>.Terminal
                do throws(Cache<String, Int>.Error) {
                    let value = try await cache.value(for: "stuck") { 0 }
                    outcome = .succeeded(value)
                } catch {
                    outcome = .threw(error)
                }
                await waiterOutcome.record(outcome)
                _ = waiterCompleted.open()
            }

            await waiterEnqueued.wait()
            #expect(Self.isComputing(in: cache, for: "stuck"))

            waiter.cancel()

            await waiterCompleted.wait()
            let observed = await waiterOutcome.value

            switch observed {
            case .threw(let error):
                if let cacheError = error as? Cache<String, Int>.Error {
                    guard case .cancelled = cacheError else {
                        Issue.record("expected .cancelled, got \(cacheError)")
                        break
                    }
                } else {
                    Issue.record("expected a Cache.Error, got \(type(of: error)): \(error)")
                }

            case .succeeded(let value):
                Issue.record(
                    "expected cancellation to resume the waiter with .cancelled, but it succeeded with \(value)"
                )

            case nil:
                Issue.record("waiter completed without recording a terminal result")
            }

            _ = releaseProducer.open()
            _ = await producer.value
            _ = await waiter.value
        }
    #endif

    #if DEBUG
        @Test(.timeLimit(.minutes(1)))
        func `cancelling the computing caller makes it and its waiters throw cancelled`() async throws {
            let cache = Cache<String, Int>()
            let producerStarted = Async.Gate()
            let producerCancelled = Async.Gate()
            let waiterEnqueued = Async.Gate()

            let producer = Task { () -> Result<Int, Cache<String, Int>.Error> in
                do throws(Cache<String, Int>.Error) {
                    return .success(
                        try await cache.value(for: "slow") {
                            _ = producerStarted.open()
                            await withTaskCancellationHandler {
                                await producerCancelled.wait()
                            } onCancel: {
                                _ = producerCancelled.open()
                            }
                            throw CancellationError()
                        }
                    )
                } catch {
                    return .failure(error)
                }
            }
            await producerStarted.wait()

            cache.waiterEnqueued.withLock { $0.call = { _ = waiterEnqueued.open() } }
            let waiter = Task { () -> Result<Int, Cache<String, Int>.Error> in
                do throws(Cache<String, Int>.Error) {
                    return .success(try await cache.value(for: "slow") { -1 })
                } catch {
                    return .failure(error)
                }
            }
            await waiterEnqueued.wait()

            producer.cancel()

            for (name, task) in [("computing caller", producer), ("waiter", waiter)] {
                switch await task.value {
                case .failure(.cancelled):
                    break

                case .failure(let error):
                    Issue.record("expected the \(name) to throw .cancelled, got \(error)")

                case .success(let value):
                    Issue.record("expected the \(name) to throw .cancelled, got \(value)")
                }
            }

            #expect(cache.cached(for: "slow") == nil)
            #expect(cache.isEmpty)
        }
    #endif

    @Test(.timeLimit(.minutes(1)))
    func `a failed computation does not poison the next request`() async throws {
        struct Fault: Swift::Error, Equatable {
            let code: Int
        }

        let cache = Cache<String, Int>()

        do throws(Cache<String, Int>.Error) {
            _ = try await cache.value(for: "flaky") { throw Fault(code: 7) }
            Issue.record("expected the first computation's error to propagate")
        } catch {
            guard case .computeFailed(let underlying) = error,
                let computeError = underlying as? Fault
            else {
                Issue.record("expected .computeFailed(Fault), got \(error)")
                return
            }
            #expect(computeError == Fault(code: 7))
        }

        let recovered = try await cache.value(for: "flaky") { 42 }
        #expect(recovered == 42)

        #expect(cache.cached(for: "flaky") == 42)
    }
}
