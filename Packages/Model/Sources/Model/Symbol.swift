/// An enum so that an unknown symbol cannot reach the engine: Market rejects it
/// first.
public enum Symbol: Equatable, Sendable {
    case btcUSD
}
