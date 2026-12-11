import Foundation
import Model

public struct CandleService: Sendable {
    private static let count = 500
    private let client: RESTClient
    private let endpoints: ExchangeEndpoints
    private let logger = makeLogger(category: "Market")

    public init(client: RESTClient) {
        self.init(client: client, endpoints: .binance)
    }

    init(client: RESTClient, endpoints: ExchangeEndpoints) {
        self.client = client
        self.endpoints = endpoints
    }

    public func candles(
        for symbol: Symbol,
        interval: CandleInterval
    ) async throws(RESTError) -> [Candle] {
        let url = endpoints.candles(for: symbol, interval: interval, count: Self.count)
        let data = try await client.data(from: url)
        do throws(RESTError) {
            return try CandleDecoder.candles(from: data)
        } catch {
            logger.error("Candle reply rejected for \(interval.exchangeCode, privacy: .public)")
            throw error
        }
    }
}
