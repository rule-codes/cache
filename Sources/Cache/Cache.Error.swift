import _Concurrency

extension Cache {

    public enum Error: Swift::Error, Sendable {

        case computeFailed(any Swift::Error)

        case cancelled
    }
}

extension Cache.Error {

    @usableFromInline
    init<Failure: Swift::Error>(failure: Failure) {
        self = failure is CancellationError ? .cancelled : .computeFailed(failure)
    }
}
