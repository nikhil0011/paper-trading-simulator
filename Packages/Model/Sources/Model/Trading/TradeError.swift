/// Why a trade was refused. It lives here so that a refusal can be saved.
/// The raw values are saved in the database: a renamed case keeps its old value.
public enum TradeError: String, Error, Equatable, Sendable, CaseIterable {
    case amountNotPositive = "amountNotPositive"
    case noPrice = "noPrice"
    case stalePrice = "stalePrice"
    case insufficientUSD = "insufficientUSD"
    case insufficientBTC = "insufficientBTC"
    case amountTooSmall = "amountTooSmall"
    case duplicateTrade = "duplicateTrade"
}
