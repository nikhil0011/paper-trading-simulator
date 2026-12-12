struct Backoff: Sendable {
    static let standard = Backoff(
        base: .seconds(1),
        cap: .seconds(30),
        jitter: {
            Double.random(in: 0...1)
        }
    )
    let base: Duration
    let cap: Duration
    let jitter: @Sendable () -> Double

    // Jitter only shortens the wait, so the cap is never passed.
    func delay(forFailures failures: Int) -> Duration {
        let doubled = base * (1 << min(failures, 20))
        let capped = min(doubled, cap)
        return capped * (0.5 + 0.5 * jitter())
    }
}
