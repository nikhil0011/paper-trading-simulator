import Foundation
import Model
import Testing

@testable import Market

/// One row as the exchange sends it. Each value is raw JSON, so a test can break one.
private func row(
    openTime: String = "1796995260000",
    open: String = "\"46808.68000000\"",
    high: String = "\"46813.72000000\"",
    low: String = "\"46773.00000000\"",
    close: String = "\"46783.62000000\"",
    volume: String = "\"14.27395000\""
) -> String {
    let fields = [openTime, open, high, low, close, volume, "1796995319999"]
    let unused = ["\"668000.1\"", "912", "\"7.1\"", "\"332000.5\"", "\"0\""]
    return "[\((fields + unused).joined(separator: ","))]"
}

private func reply(_ rows: String...) -> Data {
    Data("[\(rows.joined(separator: ","))]".utf8)
}

private func decimal(_ text: String) -> Decimal {
    Decimal(string: text, locale: Locale(identifier: "en_US_POSIX"))!
}

private let later = "1796995320000"

struct CandleDecoderTests {
    @Test func aRowBecomesACandleWithExactAmounts() throws {
        let candles = try CandleDecoder.candles(from: reply(row()))

        let expected = Candle(
            openTime: Date(timeIntervalSince1970: 1_796_995_260),
            open: decimal("46808.68"),
            high: decimal("46813.72"),
            low: decimal("46773"),
            close: decimal("46783.62"),
            volume: decimal("14.27395"),
            isForming: true
        )
        #expect(candles == [expected])
    }

    @Test func onlyTheLastCandleIsStillForming() throws {
        let candles = try CandleDecoder.candles(from: reply(row(), row(openTime: later)))

        #expect(candles.map(\.isForming) == [false, true])
    }

    @Test func anEmptyReplyHasNoCandles() throws {
        #expect(try CandleDecoder.candles(from: reply()).isEmpty)
    }

    @Test(arguments: [
        "[1796995320000,\"1\",\"1\",\"1\",\"1\"]",
        row(openTime: "\"1796995320000\""),
        row(openTime: "1796995320000.5"),
        row(openTime: later, open: "46808.68"),
        row(openTime: later, open: "null"),
        row(openTime: later, close: "\"\""),
        row(openTime: later, close: "\"12abc\""),
        row(openTime: later, close: "\"4e4\""),
        row(openTime: later, low: "\"0\""),
        row(openTime: later, low: "\"-1\""),
        row(openTime: later, volume: "\"-1\""),
        row(openTime: later, high: "\"46783.00\""),
        row(openTime: later, low: "\"46800.00\""),
        row(),
        row(openTime: "1796995200000"),
    ])
    func oneBadRowRejectsTheWholeReply(bad: String) {
        #expect(throws: RESTError.decoding) {
            try CandleDecoder.candles(from: reply(row(), bad))
        }
    }

    @Test(arguments: ["", "{}", "{\"code\":-1121}", "[1,2]", "<html></html>"])
    func aReplyThatIsNotAListOfRowsIsRejected(text: String) {
        #expect(throws: RESTError.decoding) {
            try CandleDecoder.candles(from: Data(text.utf8))
        }
    }
}

struct CandleServiceTests {
    @Test(arguments: [
        (CandleInterval.oneMinute, "1m"),
        (.fiveMinutes, "5m"),
        (.fifteenMinutes, "15m"),
        (.oneHour, "1h"),
        (.oneDay, "1d"),
    ])
    func itAsksForTheLatestFiveHundredCandles(interval: CandleInterval, code: String) async throws {
        let transport = FakeTransport([.status(200, body: "[]")])

        _ = try await service(transport).candles(for: .btcUSD, interval: interval)

        let asked = await transport.requests.first?.url?.absoluteString
        let base = "https://data-api.binance.vision/api/v3/klines"
        #expect(asked == "\(base)?symbol=BTCUSDT&interval=\(code)&limit=500")
    }

    @Test func itUsesTheEndpointsItWasGiven() async throws {
        let transport = FakeTransport([.status(200, body: "[]")])
        let endpoints = ExchangeEndpoints(
            restBase: URL(string: "https://example.com")!,
            streamBase: URL(string: "wss://example.com")!
        )
        let client = RESTClient(transport: transport) { _ in }

        _ = try await CandleService(client: client, endpoints: endpoints)
            .candles(for: .btcUSD, interval: .standard)

        #expect(await transport.requests.first?.url?.host() == "example.com")
    }

    @Test func itReturnsTheDecodedCandles() async throws {
        let body = String(decoding: reply(row()), as: UTF8.self)
        let transport = FakeTransport([.status(200, body: body)])

        let candles = try await service(transport).candles(for: .btcUSD, interval: .standard)

        #expect(candles.map(\.close) == [decimal("46783.62")])
    }

    @Test func anUnreadableReplyIsADecodingError() async {
        let transport = FakeTransport([.status(200, body: "oops")])

        await #expect(throws: RESTError.decoding) {
            try await service(transport).candles(for: .btcUSD, interval: .standard)
        }
    }

    @Test func aFailedRequestKeepsItsOwnError() async {
        let transport = FakeTransport([.status(500)])

        await #expect(throws: RESTError.server(status: 500)) {
            try await service(transport).candles(for: .btcUSD, interval: .standard)
        }
    }
}

extension CandleServiceTests {
    private func service(_ transport: FakeTransport) -> CandleService {
        CandleService(client: RESTClient(transport: transport) { _ in })
    }
}
