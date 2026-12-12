struct Backoff: Sendable {
    let base: Duration
    let cap: Duration
    let jitter: @Sendable () -> Double

    static let standard = Backoff(
        base: .seconds(1),
        cap: .seconds(30),
        jitter: {
            Double.random(in: 0...1)
        }
    )

    func delay(forFailures failures: Int) -> Duration {
        let exponentialWait = base * (1 << min(failures, 20))
        let capped = min(exponentialWait, cap)
        let jitteredWait = capped * (0.5 + 0.5 * jitter())
        return jitteredWait
    }
}
