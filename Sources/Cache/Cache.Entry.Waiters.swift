public import Async
public import Async_Waiter
public import Memory
public import Queue

extension Cache.Entry {

    @usableFromInline
    final class Waiters {
        @usableFromInline
        var queue: Async.Waiter.Queue.Unbounded<Outcome, Void>

        @inlinable
        package init() {
            self.queue = Async.Waiter.Queue.Unbounded<Outcome, Void>()
        }
    }
}

extension Cache.Entry.Waiters {

    @usableFromInline
    typealias Outcome = Result<Value, Cache.Error>

}
