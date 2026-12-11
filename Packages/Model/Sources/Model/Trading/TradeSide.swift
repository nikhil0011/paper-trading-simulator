/// The raw values are saved in the database: a renamed case keeps its old value.
public enum TradeSide: String, Equatable, Sendable {
    case buy = "buy"
    case sell = "sell"
}
