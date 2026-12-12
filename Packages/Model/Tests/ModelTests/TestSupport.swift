import Model

struct FixedTime: TimeProvider {
    let now: ContinuousClock.Instant
}
