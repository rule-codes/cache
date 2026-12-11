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

extension Cache.Error: CustomStringConvertible {

    public var description: String {
        switch self {
        #if hasFeature(Embedded)
            case .computeFailed:
                "Cache.Error.computeFailed"
        #else
            case .computeFailed(let error):
                "Cache.Error.computeFailed(\(error))"
        #endif

        case .cancelled:
            "Cache.Error.cancelled"
        }
    }
}
