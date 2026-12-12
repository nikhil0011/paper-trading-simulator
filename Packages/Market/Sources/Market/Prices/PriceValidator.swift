import Foundation
import Model

struct PriceValidator: Sendable {
    private var lastPrice: Decimal?

    mutating func price(from data: Data) throws(Rejection) -> Decimal {
        guard
            let trade = try? JSONDecoder().decode(TradeMessage.self, from: data),
            trade.event == StreamKind.trade.rawValue
        else {
            throw .structure
        }
        guard let price = ExchangeNumber.decimal(from: trade.price) else {
            throw .number
        }
        guard
            price > 0,
            trade.symbol == Symbol.btcUSD.exchangeCode
        else {
            throw .sanity
        }
        if let lastPrice, abs(price - lastPrice) / lastPrice > Limit.largestJump {
            throw .jump
        }
        lastPrice = price
        return price
    }

    mutating func forgetLastPrice() {
        lastPrice = nil
    }

    enum Rejection: Error, Equatable, Sendable {
        case structure
        case number
        case sanity
        case jump
    }

    private enum Limit {
        /// 10% of the last accepted price.
        static let largestJump = Decimal(sign: .plus, exponent: -1, significand: 1)
    }

    private struct TradeMessage: Decodable {
        let event: String
        let symbol: String
        let price: String

        enum CodingKeys: String, CodingKey {
            case event = "e"
            case symbol = "s"
            case price = "p"
        }
    }
}
