/// Why a trade was refused. It lives here so that a refusal can be saved.
public enum TradeError: Error, Equatable, Sendable {
    case amountNotPositive
    case noPrice
    case stalePrice
    case insufficientUSD
    case insufficientBTC
    case amountTooSmall
    case duplicateTrade
}
