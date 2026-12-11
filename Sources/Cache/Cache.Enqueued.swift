#if DEBUG
    extension Cache {
        struct Enqueued: Sendable {
            var call: (@Sendable () -> Void)?
        }
    }
#endif
