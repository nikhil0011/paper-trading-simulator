/// Injected so tests can move time without waiting. Monotonic: changing the
/// phone's clock does not affect it.
public protocol TimeProvider: Sendable {
    var now: ContinuousClock.Instant { get }
}

public struct ContinuousTimeProvider: TimeProvider {
    public init() {}

    public var now: ContinuousClock.Instant { .now }
}
