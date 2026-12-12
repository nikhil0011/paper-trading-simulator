public struct StalePriceRule: Sendable {
    private let time: any TimeProvider
    private let maximumAge: Duration

    public init(time: any TimeProvider, maximumAge: Duration = .seconds(5)) {
        self.time = time
        self.maximumAge = maximumAge
    }

    public func isStale(_ snapshot: PriceSnapshot) -> Bool {
        snapshot.receivedAt.duration(to: time.now) > maximumAge
    }

    public func timeLeft(for snapshot: PriceSnapshot) -> Duration {
        max(maximumAge - snapshot.receivedAt.duration(to: time.now), .zero)
    }
}
