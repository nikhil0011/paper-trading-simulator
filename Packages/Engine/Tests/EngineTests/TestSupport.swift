import Foundation
import Model

struct FixedTime: TimeProvider {
    let now: ContinuousClock.Instant
}

/// Built from text because a `Decimal` literal can pick up binary noise.
func decimal(_ text: String) -> Decimal {
    Decimal(string: text, locale: Locale(identifier: "en_US_POSIX"))!
}
