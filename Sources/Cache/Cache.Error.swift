import _Concurrency

extension Cache {

    public enum Error: Swift::Error, Sendable {

        // WHY: callers that join one computation pass closures of different failure types, and share its failure.
        // swiftlint:disable:next no_any_protocol_existential
        case computeFailed(any Swift::Error)

        case cancelled
    }
}

extension Cache.Error {

    /// The error a caller sees when a computation ends with `failure`:
    /// `.cancelled` for a `CancellationError`, `.computeFailed` otherwise.
    /// The computing caller and every waiter map through this one place.
    @usableFromInline
    init<Failure: Swift::Error>(failure: Failure) {
        self = failure is CancellationError ? .cancelled : .computeFailed(failure)
    }
}

extension Cache.Error: CustomStringConvertible {

    public var description: String {
        switch self {
        #if hasFeature(Embedded)
            // Embedded Swift cannot describe an existential error.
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
