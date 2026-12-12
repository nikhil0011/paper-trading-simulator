import Foundation
import Model
import Testing

struct WalletValueTests {
    @Test(arguments: [
        ("10000", "0", "60000", "10000"),
        ("2500", "0.5", "60000", "32500"),
        ("0", "0.00000001", "60000", "0"),
        ("100", "0.00033333", "60000", "120"),
    ])
    func theTotalIsTheDollarsPlusTheBitcoinAtThePrice(
        usd: String,
        btc: String,
        price: String,
        total: String
    ) throws {
        let wallet = Wallet(
            usd: try #require(Decimal(string: usd)),
            btc: try #require(Decimal(string: btc))
        )

        let value = wallet.totalValue(at: try #require(Decimal(string: price)))

        #expect(value == Money(try #require(Decimal(string: total)), .usd))
    }
}
