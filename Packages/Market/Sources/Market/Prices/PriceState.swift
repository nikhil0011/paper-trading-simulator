import Model

public enum PriceState: Equatable, Sendable {
    case noPrice
    case fresh(PriceSnapshot)
    case stale(PriceSnapshot)
}
