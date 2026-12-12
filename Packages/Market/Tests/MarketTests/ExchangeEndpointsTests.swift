import Foundation
import Model
import Testing

@testable import Market

private let base = "https://data-api.binance.vision/api/v3/klines"

struct ExchangeEndpointsTests {
    @Test(arguments: [
        (CandleInterval.oneMinute, "1m"),
        (.fiveMinutes, "5m"),
        (.fifteenMinutes, "15m"),
        (.oneHour, "1h"),
        (.oneDay, "1d"),
    ])
    func eachIntervalHasItsExchangeCode(interval: CandleInterval, code: String) {
        #expect(interval.exchangeCode == code)
    }

    @Test func everyIntervalIsCovered() {
        #expect(CandleInterval.allCases.count == 5)
    }

    @Test func theCandleAddressNamesTheSymbolTheIntervalAndTheCount() {
        let url = ExchangeEndpoints.binance.candles(for: .btcUSD, interval: .oneHour, count: 500)

        #expect(url.absoluteString == "\(base)?symbol=BTCUSDT&interval=1h&limit=500")
    }

    @Test func theCandleStreamAddressNamesThePairAndTheInterval() {
        let url = ExchangeEndpoints.binance.candleStream(for: .btcUSD, interval: .oneMinute)

        #expect(url.absoluteString == "wss://data-stream.binance.vision/ws/btcusdt@kline_1m")
    }

    @Test func theTradeStreamAddressNamesThePair() {
        let url = ExchangeEndpoints.binance.tradeStream(for: .btcUSD)

        #expect(url.absoluteString == "wss://data-stream.binance.vision/ws/btcusdt@trade")
    }

    @Test(arguments: [(-5, 1), (0, 1), (1, 1), (999, 999), (1_000, 1_000), (5_000, 1_000)])
    func theCountStaysWithinWhatTheExchangeAccepts(asked: Int, sent: Int) {
        let url = ExchangeEndpoints.binance.candles(
            for: .btcUSD,
            interval: .oneMinute,
            count: asked
        )

        #expect(url.query?.hasSuffix("limit=\(sent)") == true)
    }

    @Test func anotherHostCanBeUsed() throws {
        let local = ExchangeEndpoints(
            restBase: URL(string: "http://localhost:8080")!,
            streamBase: URL(string: "ws://localhost:8081")!
        )

        let url = local.candles(for: .btcUSD, interval: .oneMinute, count: 10)

        #expect(url.host() == "localhost")
        #expect(url.port == 8080)
        #expect(url.path() == "/api/v3/klines")
    }
}
