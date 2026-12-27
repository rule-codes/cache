public import Array
internal import Async
public import Async_Waiter
public import Buffer
public import Buffer_Linear
public import Buffer_Ring
public import Memory
public import Queue
import Standard_Library_Extensions
public import Storage
public import Synchronization
import _Concurrency

public final class Cache<Key: Hashable & Sendable, Value: Sendable>: Sendable {
    // SAFETY: every task that asks for a key reads and writes the entries from synchronous code, often while the
    // task is being cancelled; the lock is held only for a dictionary step and never across an await.
    @usableFromInline
    let _storage: Mutex<State>

    #if DEBUG
        // SAFETY: a test sets the hook from its own task while the cache calls it from the waiting task, in
        // synchronous code; the lock is held only to read or write the closure.
        let waiterEnqueued: Mutex<Enqueued>

        public init() {
            self._storage = Mutex(State())
            self.waiterEnqueued = Mutex(Enqueued())
        }
    #else
        public init() {
            self._storage = Mutex(State())
        }
    #endif
}

extension Cache {

    public typealias _Value = Value
}

extension Cache {

    public func value<Failure: Swift::Error>(
        for key: Key,

        compute: @Sendable () async throws(Failure) -> Value
    ) async throws(Cache.Error) -> Value {

        var action = _storage.withLock { $0.action(for: key) }
        while true {
            switch action {
            case .returnValue(let value):
                return value

            case .fail(let error):
                throw error

            case .join:
                action = await join(key)

            case .compute(let number):
                return try await computeAndPublish(key: key, number, compute: compute)
            }
        }
    }
}

extension Cache {

    @usableFromInline
    func join(_ key: Key) async -> Action {
        let flag = Async.Waiter.Flag()

        return await withTaskCancellationHandler {
            await withCheckedContinuation { (continuation: CheckedContinuation<Action, Never>) in
                let resume: @Sendable (Action) -> Void = { continuation.resume(returning: $0) }
                let resumption = _storage.withLock { state -> Async.Waiter.Resumption? in
                    guard case .computing(let waiters) = state.entries[key]?.state else {
                        let action = state.action(for: key)
                        return Async.Waiter.Resumption { resume(action) }
                    }

                    if flag.cancelled {
                        return Async.Waiter.Resumption { resume(.fail(.cancelled)) }
                    }

                    let asyncContinuation = Async.Continuation<Entry.Waiters.Outcome> { outcome in
                        switch outcome {
                        case .success(let value): resume(.returnValue(value))
                        case .failure(let error): resume(.fail(error))
                        }
                    }
                    let waiterEntry = Async.Waiter.Entry(
                        continuation: asyncContinuation,
                        flag: flag
                    )
                    waiters.queue.enqueue(waiterEntry)
                    return nil
                }

                if let resumption {
                    resumption.resume()
                } else {
                    #if DEBUG
                        waiterEnqueued.withLock { $0.call }?()
                    #endif
                }
            }
        } onCancel: {

            if flag.cancel() {
                pumpCancelledWaiters(of: key)
            }
        }
    }
}

extension Cache {

    @usableFromInline
    func pumpCancelledWaiters(of key: Key) {
        var resumptions = Resumptions(initialCapacity: 0)
        _storage.withLock { state in
            guard case .computing(let waiters) = state.entries[key]?.state else {

                return
            }

            var flagged = Async.Waiter.Queue.Drain<
                Async.Waiter.Queue.Flagged<Entry.Waiters.Outcome, Void>
            >()
            waiters.queue.reap(into: &flagged)

            while let flaggedEntry = flagged.dequeue() {
                resumptions.append(
                    flaggedEntry.resumption { _ in .failure(.cancelled) }
                )
            }
        }

        resumptions.drain { $0.resume() }
    }
}

extension Cache {

    @usableFromInline
    func computeAndPublish<Failure: Swift::Error>(
        key: Key,
        _ number: UInt64,

        compute: @Sendable () async throws(Failure) -> Value
    ) async throws(Cache.Error) -> Value {

        let result: Entry.Waiters.Outcome

        do throws(Failure) {
            let value = try await compute()
            result = .success(value)
        } catch {
            result = .failure(Error(failure: error))
        }

        var resumptions = Resumptions(initialCapacity: 0)
        _storage.withLock { state in
            guard let entry = state.entries[key], entry.number == number, case .computing(let waiters) = entry.state else {

                return
            }

            switch result {
            case .success(let value):
                state.entries[key] = Entry(number: number, state: .ready(value))

            case .failure:

                state.entries.removeValue(forKey: key)
            }

            waiters.queue.drain { waiterEntry in

                if waiterEntry.flag.cancelled {
                    resumptions.append(waiterEntry.resumption(with: .failure(.cancelled)))
                } else {
                    resumptions.append(waiterEntry.resumption(with: result))
                }
            }
        }

        resumptions.drain { $0.resume() }

        switch result {
        case .success(let value):
            return value

        case .failure(let error):
            throw error
        }
    }
}

extension Cache {

    @inlinable
    public func cached(for key: Key) -> Value? {
        _storage.withLock { state in
            guard let entry = state.entries[key] else {
                return nil
            }
            if case .ready(let value) = entry.state {
                return value
            }
            return nil
        }
    }

    @inlinable
    public func contains(key: Key) -> Bool {
        cached(for: key) != nil
    }

    @inlinable
    public var count: Int {
        _storage.withLock { state in
            state.entries.count
        }
    }

    @inlinable
    public var isEmpty: Bool {
        _storage.withLock { state in
            state.entries.isEmpty
        }
    }
}

extension Cache {

    @inlinable
    public func keep(_ value: Value, for key: Key) {
        var resumptions: Resumptions?
        _storage.withLock { state in

            if let existingEntry = state.entries[key],
                case .computing(let waiters) = existingEntry.state
            {
                Self.collect(waiters, .success(value), into: &resumptions)
            }

            state.keep(value, for: key)
        }

        resumptions?.drain { $0.resume() }
    }

    @discardableResult
    @inlinable
    public func removeValue(
        for key: Key,
        when condition: @Sendable (Value) -> Bool
    ) -> Value? {
        let captured = _storage.withLock { state -> (UInt64, Value)? in
            guard let entry = state.entries[key],
                case .ready(let value) = entry.state
            else {
                return nil
            }

            return (entry.number, value)
        }

        guard let (number, value) = captured, condition(value) else {
            return nil
        }

        return _storage.withLock { state in
            guard let current = state.entries[key],
                current.number == number,
                case .ready = current.state
            else {
                return nil
            }

            state.entries.removeValue(forKey: key)
            return value
        }
    }

    @discardableResult
    @inlinable
    public func removeValue(for key: Key) -> Value? {
        var resumptions: Resumptions?
        let value = _storage.withLock { state -> Value? in
            guard let entry = state.entries.removeValue(forKey: key) else {
                return nil
            }

            switch entry.state {
            case .ready(let value):
                return value

            case .computing(let waiters):

                Self.collect(waiters, .failure(.cancelled), into: &resumptions)
                return nil
            }
        }

        resumptions?.drain { $0.resume() }

        return value
    }

    @inlinable
    public func removeAll() {
        var resumptions: Resumptions?
        _storage.withLock { state in
            for (_, entry) in state.entries {
                if case .computing(let waiters) = entry.state {
                    Self.collect(waiters, .failure(.cancelled), into: &resumptions)
                }
            }

            state.entries.removeAll()
        }

        resumptions?.drain { $0.resume() }
    }
}

extension Cache {

    @usableFromInline
    typealias Resumptions = __Array<Buffer<Storage::Storage<Memory.Allocator<Memory.Heap>>.Contiguous<Async.Waiter.Resumption>>.Linear>

    @inlinable
    static func collect(
        _ waiters: Entry.Waiters,
        _ outcome: Entry.Waiters.Outcome,
        into resumptions: inout Resumptions?
    ) {
        if resumptions == nil {
            resumptions = Resumptions(initialCapacity: 0)
        }
        waiters.queue.drain { waiterEntry in
            resumptions?.append(waiterEntry.resumption(with: outcome))
        }
    }
}
