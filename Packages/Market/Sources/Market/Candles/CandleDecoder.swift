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

    static func liveCandle(
        from data: Data,
        symbol: Symbol,
        interval: CandleInterval
    ) throws(RESTError) -> Candle {
        guard
            let message = try? JSONDecoder().decode(Message.self, from: data),
            message.event == StreamKind.candle.rawValue,
            message.symbol == symbol.exchangeCode,
            message.kline.interval == interval.exchangeCode
        else {
            throw .decoding
        }
        let kline = message.kline
        let row = Row(
            openTime: kline.openTime,
            open: kline.open,
            high: kline.high,
            low: kline.low,
            close: kline.close,
            volume: kline.volume
        )
        return try candle(from: row, isForming: !kline.isClosed)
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

        init(
            openTime: Int64,
            open: String,
            high: String,
            low: String,
            close: String,
            volume: String
        ) {
            self.openTime = openTime
            self.open = open
            self.high = high
            self.low = low
            self.close = close
            self.volume = volume
        }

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

    private struct Message: Decodable {
        let event: String
        let symbol: String
        let kline: Kline

        enum CodingKeys: String, CodingKey {
            case event = "e"
            case symbol = "s"
            case kline = "k"
        }

        struct Kline: Decodable {
            let openTime: Int64
            let interval: String
            let open: String
            let high: String
            let low: String
            let close: String
            let volume: String
            let isClosed: Bool

            enum CodingKeys: String, CodingKey {
                case openTime = "t"
                case interval = "i"
                case open = "o"
                case high = "h"
                case low = "l"
                case close = "c"
                case volume = "v"
                case isClosed = "x"
            }
        }
    }
}
