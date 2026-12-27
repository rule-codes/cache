extension Cache {

    @usableFromInline
    enum Action: Sendable {
        case returnValue(Value)

        case fail(Cache.Error)

        case join
        case compute(UInt64)
    }
}
