import Foundation
import Model

public enum WalletStoreError: Error, Equatable {
    /// A saved value that cannot be read. It is never skipped or guessed.
    case unreadable(String)
}

extension Decimal {
    // Strict, because `Decimal(string:)` reads "12abc" as 12.
    init(stored text: String) throws {
        let locale = Locale(identifier: "en_US_POSIX")
        guard
            let value = Decimal(string: text, locale: locale),
            value.description == text
        else {
            throw WalletStoreError.unreadable(text)
        }
        self = value
    }
}

private func stored<Value: RawRepresentable<String>>(_ word: String) throws -> Value {
    guard let value = Value(rawValue: word) else {
        throw WalletStoreError.unreadable(word)
    }
    return value
}

extension WalletModel {
    convenience init(_ wallet: Wallet) {
        self.init(usdBalance: "", btcBalance: "", averageCost: "")
        update(from: wallet)
    }

    func update(from wallet: Wallet) {
        usdBalance = wallet.usdBalance.amount.description
        btcBalance = wallet.btcBalance.amount.description
        averageCost = wallet.averageCost.description
    }

    func wallet() throws -> Wallet {
        Wallet(
            usd: try Decimal(stored: usdBalance),
            btc: try Decimal(stored: btcBalance),
            averageCost: try Decimal(stored: averageCost)
        )
    }
}

extension TradeModel {
    convenience init(_ record: TradeRecord) {
        let refusal: TradeError? =
            switch record.status {
            case .filled: nil
            case .refused(let error): error
            }
        self.init(
            orderID: record.id,
            number: record.number,
            side: record.side.rawValue,
            refusalReason: refusal?.rawValue,
            btcAmount: record.btcAmount?.amount.description,
            usdAmount: record.usdAmount?.amount.description,
            price: record.price?.description,
            realisedProfit: record.realisedProfit?.amount.description,
            executedAt: record.executedAt
        )
    }

    func record() throws -> TradeRecord {
        func money(_ text: String?, _ currency: Currency) throws -> Money? {
            try text.map { Money(try Decimal(stored: $0), currency) }
        }
        return TradeRecord(
            id: orderID,
            number: number,
            side: try stored(side),
            status: try refusalReason.map { .refused(try stored($0)) } ?? .filled,
            btcAmount: try money(btcAmount, .btc),
            usdAmount: try money(usdAmount, .usd),
            price: try price.map { try Decimal(stored: $0) },
            realisedProfit: try money(realisedProfit, .usd),
            executedAt: executedAt
        )
    }
}
