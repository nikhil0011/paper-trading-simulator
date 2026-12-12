public struct StalePriceRule: Sendable {
    private static let smallestStep = Duration.milliseconds(1)
    private let time: any TimeProvider
    private let maximumAge: Duration

    public init(time: any TimeProvider, maximumAge: Duration = .seconds(5)) {
        self.time = time
        self.maximumAge = maximumAge
    }

    public func isStale(_ snapshot: PriceSnapshot) -> Bool {
        snapshot.receivedAt.duration(to: time.now) > maximumAge
    }

    public func timeUntilStale(for snapshot: PriceSnapshot) -> Duration {
        guard !isStale(snapshot) else {
            return .zero
        }
        return maximumAge - snapshot.receivedAt.duration(to: time.now) + Self.smallestStep
    }
}
