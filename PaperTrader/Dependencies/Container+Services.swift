import Factory
import Foundation
import Market
import Persistence

// The composition root: every service is registered here, behind a protocol,
// with an explicit scope. Singleton for the feed and the database owner;
// cached or unique for the rest. Services are added as their tickets land.
extension Container {
    var walletStore: Factory<any WalletStore> {
        self {
            DeferredWalletStore(url: .applicationSupportDirectory.appending(path: "wallet.store"))
        }
        .singleton
    }

    private var liveMarket: Factory<any LiveMarket> {
        self {
            let service = CandleService(client: RESTClient())
            return MarketSession(loader: CandleLoader(service: service))
        }
        .singleton
    }

    var marketRepository: Factory<any MarketRepository> {
        self { LiveMarketRepository(market: self.liveMarket()) }.singleton
    }

    var tradingRepository: Factory<any TradingRepository> {
        self { LiveTradingRepository(store: self.walletStore(), market: self.liveMarket()) }.cached
    }
}
