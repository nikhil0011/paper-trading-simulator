import Foundation
import Model

struct ExchangeEndpoints: Sendable {
    static let maximumCandleCount = 1_000
    static let binance = ExchangeEndpoints(
        restBase: URL(string: "https://data-api.binance.vision")!,
        streamBase: URL(string: "wss://data-stream.binance.vision")!
    )
    let restBase: URL
    let streamBase: URL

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

    func candleStream(for symbol: Symbol, interval: CandleInterval) -> URL {
        let pair = symbol.exchangeCode.lowercased()
        let name = "\(pair)@\(StreamKind.candle.rawValue)_\(interval.exchangeCode)"
        return
            streamBase
            .appending(path: Path.stream.rawValue)
            .appending(path: name)
    }
}

enum StreamKind: String {
    case candle = "kline"
}

private enum Path: String {
    case candles = "api/v3/klines"
    case stream = "ws"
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
