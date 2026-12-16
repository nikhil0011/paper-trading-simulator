import Foundation
import Model
import Testing

@testable import Market
@testable import PaperTrader

private actor RecordingMarket: LiveMarket {
    nonisolated let candles: AsyncStream<CandleSet>
    nonisolated let prices: AsyncStream<PriceState>
    nonisolated let connections: AsyncStream<ConnectionState>
    nonisolated let connectionOutput: AsyncStream<ConnectionState>.Continuation
    nonisolated let candleOutput: AsyncStream<CandleSet>.Continuation
    nonisolated let priceOutput: AsyncStream<PriceState>.Continuation
    private(set) var calls: [String] = []

    init() {
        (candles, candleOutput) = AsyncStream.makeStream(of: CandleSet.self)
        (prices, priceOutput) = AsyncStream.makeStream(of: PriceState.self)
        (connections, connectionOutput) = AsyncStream.makeStream(of: ConnectionState.self)
    }

    func select(_ interval: CandleInterval) {}

    func reload() {}

    func resume() {
        calls.append("resume")
    }

    func pause() {
        calls.append("pause")
    }

    func priceForTrade() -> PriceSnapshot? {
        nil
    }
}

private let fresh = PriceState.fresh(PriceSnapshot(price: 50_000, receivedAt: .now))

struct MarketRepositoryTests {
    @Test(.timeLimit(.minutes(1)))
    func everyScreenGetsThePrice() async {
        let market = RecordingMarket()
        let repository = LiveMarketRepository(market: market)
        var first = await repository.prices().makeAsyncIterator()
        var second = await repository.prices().makeAsyncIterator()
        await repository.resume()

        market.priceOutput.yield(fresh)

        #expect(await first.next() == fresh)
        #expect(await second.next() == fresh)
    }

    @Test(.timeLimit(.minutes(1)))
    func aScreenOpenedLaterStartsWithTheLatestPrice() async {
        let market = RecordingMarket()
        let repository = LiveMarketRepository(market: market)
        var first = await repository.prices().makeAsyncIterator()
        await repository.resume()
        market.priceOutput.yield(fresh)
        _ = await first.next()

        var later = await repository.prices().makeAsyncIterator()

        #expect(await later.next() == fresh)
    }

    @Test(.timeLimit(.minutes(1)))
    func aClosedScreenDoesNotStopTheOthers() async {
        let market = RecordingMarket()
        let repository = LiveMarketRepository(market: market)
        let closed = await repository.prices()
        let reading = Task {
            for await _ in closed {}
        }
        reading.cancel()
        await reading.value
        var open = await repository.prices().makeAsyncIterator()
        await repository.resume()

        market.priceOutput.yield(fresh)

        #expect(await open.next() == fresh)
    }

    @Test(.timeLimit(.minutes(1)))
    func theCandlesReachTheScreen() async {
        let market = RecordingMarket()
        let repository = LiveMarketRepository(market: market)
        var candles = await repository.candles().makeAsyncIterator()
        await repository.resume()
        let set = CandleSet(candles: [], interval: .oneMinute)

        market.candleOutput.yield(set)

        #expect(await candles.next() == set)
    }

    @Test(.timeLimit(.minutes(1)))
    func theConnectionStateReachesTheScreen() async {
        let market = RecordingMarket()
        let repository = LiveMarketRepository(market: market)
        var connections = await repository.connections().makeAsyncIterator()
        await repository.resume()

        market.connectionOutput.yield(.connected)

        #expect(await connections.next() == .connected)
    }

    @Test func pausingAndResumingReachTheMarket() async {
        let market = RecordingMarket()
        let repository = LiveMarketRepository(market: market)

        await repository.resume()
        await repository.pause()
        await repository.resume()

        #expect(await market.calls == ["resume", "pause", "resume"])
    }
}
