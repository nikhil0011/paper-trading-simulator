import Foundation
import Model

public struct CandleService: Sendable {
    private static let endpoint = URL(string: "https://data-api.binance.vision/api/v3/klines")!
    private static let count = 500
    private let client: RESTClient
    private let logger = makeLogger(category: "Market")

    public init(client: RESTClient) {
        self.client = client
    }

    /// Oldest first. The last one is still forming.
    public func candles(
        for symbol: Symbol,
        interval: CandleInterval
    ) async throws(RESTError) -> [Candle] {
        let url = Self.endpoint.appending(queryItems: [
            URLQueryItem(name: "symbol", value: symbol.exchangeCode),
            URLQueryItem(name: "interval", value: interval.rawValue),
            URLQueryItem(name: "limit", value: String(Self.count)),
        ])
        let data = try await client.data(from: url)
        do throws(RESTError) {
            return try CandleDecoder.candles(from: data)
        } catch {
            logger.error("Candle reply rejected for \(interval.rawValue, privacy: .public)")
            throw error
        }
    }
}

extension Symbol {
    fileprivate var exchangeCode: String {
        switch self {
        case .btcUSD: "BTCUSDT"
        }
    }
}
