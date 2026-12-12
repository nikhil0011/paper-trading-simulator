import Foundation
import Model

struct PriceValidator: Sendable {
    static let maximumJump = Decimal(string: "0.10", locale: Locale(identifier: "en_US_POSIX"))!
    private var lastAccepted: Decimal?
    private let logger = makeLogger(category: "Market")

    mutating func validate(
        _ data: Data,
        receivedAt: ContinuousClock.Instant
    ) throws(PriceRejection) -> PriceTick {
        do {
            let price = try accept(data)
            lastAccepted = price
            return PriceTick(symbol: .btcUSD, price: price, receivedAt: receivedAt)
        } catch {
            logger.debug("price dropped: \(String(describing: error), privacy: .public)")
            throw error
        }
    }

    private func accept(_ data: Data) throws(PriceRejection) -> Decimal {
        guard
            let message = try? JSONDecoder().decode(TradeMessage.self, from: data),
            message.event == TradeMessage.tradeEvent
        else {
            throw .structure
        }
        guard
            message.price.wholeMatch(of: /[0-9]+(\.[0-9]+)?/) != nil,
            let price = Decimal(string: message.price, locale: Locale(identifier: "en_US_POSIX"))
        else {
            throw .number
        }
        guard
            price > 0,
            message.symbol == Symbol.btcUSD.exchangeCode
        else {
            throw .sanity
        }
        if let last = lastAccepted, abs(price - last) / last > Self.maximumJump {
            throw .jump
        }
        return price
    }

    private struct TradeMessage: Decodable {
        static let tradeEvent = "trade"

        let event: String
        let symbol: String
        let price: String

        enum CodingKeys: String, CodingKey {
            case event = "e"
            case symbol = "s"
            case price = "p"
        }
    }

    enum PriceRejection: Error, Equatable, Sendable {
        case structure
        case number
        case sanity
        case jump
    }
}
