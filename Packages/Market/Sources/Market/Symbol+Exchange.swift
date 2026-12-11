import Model

extension Symbol {
    var exchangeCode: String {
        switch self {
        case .btcUSD: "BTCUSDT"
        }
    }
}
