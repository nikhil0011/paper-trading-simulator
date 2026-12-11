import Foundation
import Model

struct ExchangeEndpoints: Sendable {
    static let maximumCandleCount = 1_000
    static let binance = ExchangeEndpoints(
        restBase: URL(string: "https://data-api.binance.vision")!
    )
    let restBase: URL

    func candles(for symbol: Symbol, interval: CandleInterval, count: Int) -> URL {
        let allowed = min(max(count, 1), Self.maximumCandleCount)
        return
            restBase
            .appending(path: Path.candles.rawValue)
            .appending(queryItems: [
                URLQueryItem(.symbol, symbol.exchangeCode),
                URLQueryItem(.interval, interval.exchangeCode),
                URLQueryItem(.limit, String(allowed)),
            ])
    }
}

private enum Path: String {
    case candles = "api/v3/klines"
}

private enum QueryName: String {
    case symbol
    case interval
    case limit
}

extension URLQueryItem {
    fileprivate init(_ name: QueryName, _ value: String) {
        self.init(name: name.rawValue, value: value)
    }
}
