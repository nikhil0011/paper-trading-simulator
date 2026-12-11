import Foundation
import Model

enum CandleDecoder {
    /// All or nothing: dropping one bad row would leave a gap nobody notices.
    static func candles(from data: Data) throws(RESTError) -> [Candle] {
        guard let rows = try? JSONDecoder().decode([Row].self, from: data) else {
            throw .decoding
        }
        var candles: [Candle] = []
        for (index, row) in rows.enumerated() {
            let candle = try candle(from: row, isForming: index == rows.count - 1)
            if let previous = candles.last, candle.openTime <= previous.openTime {
                throw .decoding
            }
            candles.append(candle)
        }
        return candles
    }

    private static func candle(from row: Row, isForming: Bool) throws(RESTError) -> Candle {
        let open = try amount(row.open)
        let high = try amount(row.high)
        let low = try amount(row.low)
        let close = try amount(row.close)
        let volume = try amount(row.volume)
        guard
            low > 0,
            low <= min(open, close),
            high >= max(open, close)
        else {
            throw .decoding
        }
        return Candle(
            openTime: Date(timeIntervalSince1970: TimeInterval(row.openTime) / 1000),
            open: open,
            high: high,
            low: low,
            close: close,
            volume: volume,
            isForming: isForming
        )
    }

    // `Decimal(string:)` alone would read "12abc" as 12.
    private static func amount(_ text: String) throws(RESTError) -> Decimal {
        guard
            text.wholeMatch(of: /[0-9]+(\.[0-9]+)?/) != nil,
            let value = Decimal(string: text, locale: Locale(identifier: "en_US_POSIX"))
        else {
            throw .decoding
        }
        return value
    }

    /// The exchange sends a list without names; only the first six fields are used.
    private struct Row: Decodable {
        let openTime: Int64
        let open: String
        let high: String
        let low: String
        let close: String
        let volume: String

        init(from decoder: any Decoder) throws {
            var fields = try decoder.unkeyedContainer()
            openTime = try fields.decode(Int64.self)
            open = try fields.decode(String.self)
            high = try fields.decode(String.self)
            low = try fields.decode(String.self)
            close = try fields.decode(String.self)
            volume = try fields.decode(String.self)
        }
    }
}
