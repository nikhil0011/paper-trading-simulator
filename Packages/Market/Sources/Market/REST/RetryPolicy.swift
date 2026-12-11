enum RetryPolicy: Equatable, Sendable {
    case never
    case afterRateLimit(count: Int, fallbackDelay: Duration, longestWait: Duration)
}

extension RetryPolicy {
    static let standard = RetryPolicy.afterRateLimit(
        count: 1,
        fallbackDelay: .seconds(1),
        longestWait: .seconds(30)
    )

    func wait(forServerDelay asked: Duration?, retriesSoFar: Int) -> Duration? {
        switch self {
        case .never:
            return nil
        case .afterRateLimit(let count, let fallbackDelay, let longestWait):
            let delay = asked ?? fallbackDelay
            let hasRetriesLeft = retriesSoFar < count
            let isWithinLimit = delay <= longestWait
            return hasRetriesLeft && isWithinLimit ? delay : nil
        }
    }
}
