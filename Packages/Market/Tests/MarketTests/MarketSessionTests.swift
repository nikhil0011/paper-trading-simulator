import Foundation
import Model
import Testing

@testable import Market

private let trade = "{\"e\":\"trade\",\"s\":\"BTCUSDT\",\"p\":\"50000\"}"

/// Holds each retry until the test lets it go.
private actor Gate {
    nonisolated let waits: AsyncStream<Duration>
    private let waitOutput: AsyncStream<Duration>.Continuation
    private var held: CheckedContinuation<Void, Never>?

    init() {
        (waits, waitOutput) = AsyncStream.makeStream(of: Duration.self)
    }

    func pause(_ duration: Duration) async {
        await withTaskCancellationHandler {
            await withCheckedContinuation {
                held = $0
                waitOutput.yield(duration)
            }
        } onCancel: {
            Task {
                await open()
            }
        }
    }

    func open() {
        held?.resume()
        held = nil
    }
}

private struct Setup {
    let prices = [FakeSocket(), FakeSocket()]
    let candles: [FakeSocket]
    let transport: FakeTransport
    let gate = Gate()
    let session: MarketSession

    init(
        _ replies: [Reply] = [ok, ok, ok, ok],
        candles: [FakeSocket] = [FakeSocket(), FakeSocket()],
        held: Bool = false
    ) {
        self.candles = candles
        transport = FakeTransport(replies, held: held)
        let client = RESTClient(transport: transport) { _ in }
        let priceSource = SocketSource(prices)
        let candleSource = SocketSource(candles)
        session = MarketSession(
            priceFeed: SocketFeed { await priceSource.next() },
            candleFeed: { _ in
                SocketFeed(
                    makeSocket: { await candleSource.next() },
                    backoff: .standard
                ) { wait in
                    // A socket that cannot connect is tried once, then left waiting.
                    if candles.first?.canConnect == false {
                        try await Task.sleep(for: .seconds(3600))
                    }
                }
            },
            loader: CandleLoader(service: CandleService(client: client)),
            interval: .oneMinute
        ) { [gate] in
            await gate.pause($0)
        }
    }
}

private let ok = Reply.status(200, body: klineBody(0..<3))

private func unreachable() -> [FakeSocket] {
    [FakeSocket(connects: false), FakeSocket(connects: false)]
}

private func freshPrice(_ session: MarketSession) async -> Bool {
    for await state in session.prices {
        if case .fresh = state {
            return true
        }
    }
    return false
}

struct MarketSessionTests {
    @Test(.timeLimit(.minutes(1)))
    func tradingWaitsForAPrice() async {
        let setup = Setup()
        var candles = setup.session.candles.makeAsyncIterator()

        await setup.session.resume()
        _ = await candles.next()
        #expect(await setup.session.priceForTrade() == nil)
        await setup.prices[0].send(trade)
        #expect(await freshPrice(setup.session))

        #expect(await setup.session.priceForTrade()?.price == 50000)
    }

    @Test(.timeLimit(.minutes(1)))
    func aDroppedPriceConnectionBlocksTradingAtOnce() async {
        let setup = Setup()
        await setup.session.resume()
        await setup.prices[0].send(trade)
        #expect(await freshPrice(setup.session))

        await setup.prices[0].drop()

        var states = setup.session.prices.makeAsyncIterator()
        guard case .stale(let price) = await states.next() else {
            Issue.record("the price stayed fresh")
            return
        }
        #expect(price.receivedAt.duration(to: .now) < .seconds(5))
        #expect(await setup.session.priceForTrade() == nil)
    }

    @Test(.timeLimit(.minutes(1)))
    func theConnectionStateFollowsThePriceSocket() async {
        let setup = Setup()
        var connections = setup.session.connections.makeAsyncIterator()
        await setup.session.resume()
        while let state = await connections.next(), state != .connected {}

        await setup.prices[0].drop()

        #expect(await connections.next() == .reconnecting(attempt: 1))
    }

    @Test(.timeLimit(.minutes(1)))
    func aLiveCandleReachesTheChart() async {
        let setup = Setup()
        var candles = setup.session.candles.makeAsyncIterator()
        await setup.session.resume()
        var latest = await candles.next()

        let live = kline(minute: 3, close: "105")
        await setup.candles[0].send(String(decoding: live, as: UTF8.self))
        while let set = latest, set.candles.count < 4 {
            latest = await candles.next()
        }

        #expect(latest?.candles.last?.close == 105)
    }

    @Test(.timeLimit(.minutes(1)))
    func tradingDoesNotWaitForTheHistory() async {
        let setup = Setup([.status(500)])
        await setup.session.resume()
        await setup.prices[0].send(trade)
        #expect(await freshPrice(setup.session))

        #expect(await setup.session.priceForTrade()?.price == 50000)
    }

    @Test(.timeLimit(.minutes(1)))
    func aFailedLoadIsTriedAgain() async {
        let setup = Setup([.status(500), ok], candles: unreachable())
        var candles = setup.session.candles.makeAsyncIterator()
        var waits = setup.gate.waits.makeAsyncIterator()
        await setup.session.resume()
        #expect(await waits.next() != nil)

        await setup.gate.open()

        var latest = await candles.next()
        while latest?.candles.isEmpty == true {
            latest = await candles.next()
        }
        #expect(latest?.candles.count == 3)
        #expect(await setup.transport.requests.count == 2)
    }

    @Test(.timeLimit(.minutes(1)))
    func aFailedFirstLoadSaysSo() async {
        let setup = Setup([.status(500)], candles: unreachable())
        var candles = setup.session.candles.makeAsyncIterator()

        await setup.session.resume()

        let set = await candles.next()
        #expect(set?.loadFailed == true)
        #expect(set?.candles.isEmpty == true)
    }

    @Test(.timeLimit(.minutes(1)))
    func reloadingAsksForTheHistoryAgain() async {
        let setup = Setup(candles: unreachable())
        var candles = setup.session.candles.makeAsyncIterator()
        await setup.session.resume()
        _ = await candles.next()

        await setup.session.reload()
        _ = await candles.next()

        #expect(await setup.transport.requests.count == 2)
    }

    @Test(.timeLimit(.minutes(1)))
    func reloadingDoesNotSitOutTheRetryWait() async {
        let setup = Setup([.status(500), ok], candles: unreachable())
        var candles = setup.session.candles.makeAsyncIterator()
        var waits = setup.gate.waits.makeAsyncIterator()
        await setup.session.resume()
        _ = await waits.next()

        await setup.session.reload()

        var latest = await candles.next()
        while latest?.candles.isEmpty == true {
            latest = await candles.next()
        }
        #expect(latest?.candles.count == 3)
    }

    @Test(.timeLimit(.minutes(1)))
    func reloadingWhilePausedLoadsNothing() async {
        let setup = Setup()

        await setup.session.reload()

        #expect(await setup.transport.requests.isEmpty)
    }

    @Test(.timeLimit(.minutes(1)))
    func candlesAndTradingWorkWhenTheCandleSocketNeverConnects() async {
        let setup = Setup(candles: unreachable())
        var candles = setup.session.candles.makeAsyncIterator()

        await setup.session.resume()
        #expect(await candles.next()?.candles.count == 3)
        await setup.prices[0].send(trade)
        #expect(await freshPrice(setup.session))

        #expect(await setup.session.priceForTrade()?.price == 50000)
    }

    @Test(.timeLimit(.minutes(1)))
    func resumingTwiceMakesNoExtraLoad() async {
        let setup = Setup(candles: unreachable())
        var candles = setup.session.candles.makeAsyncIterator()

        await setup.session.resume()
        await setup.session.resume()
        _ = await candles.next()

        #expect(await setup.transport.requests.count == 1)
    }

    @Test(.timeLimit(.minutes(1)))
    func aCandleClosedBeforeTheSocketConnectedIsCorrected() async {
        let socket = FakeSocket(held: true)
        let later = Reply.status(200, body: klineBody(0..<4, close: "105"))
        let setup = Setup([ok, later], candles: [socket])
        var candles = setup.session.candles.makeAsyncIterator()
        await setup.session.resume()
        #expect(await candles.next()?.candles.last?.close == 100)

        await socket.open()

        let corrected = await candles.next()?.candles ?? []
        #expect(corrected.count == 4)
        #expect(corrected.dropLast().last?.close == 105)
    }

    @Test(.timeLimit(.minutes(1)))
    func aLoadAskedForWhileOneRunsStartsAfterIt() async {
        let later = Reply.status(200, body: klineBody(0..<5))
        let setup = Setup([ok, later], held: true)
        var candles = setup.session.candles.makeAsyncIterator()
        await setup.session.resume()
        while await setup.session.candleSync.latestLoadNumber < 2, !Task.isCancelled {
            await Task.yield()
        }

        await setup.transport.release()

        while let set = await candles.next(), set.candles.count < 5 {}
        #expect(await setup.transport.requests.count == 2)
    }

    @Test(.timeLimit(.minutes(1)))
    func pausingClosesBothSocketsAndBlocksTrading() async {
        let setup = Setup()
        var candles = setup.session.candles.makeAsyncIterator()
        await setup.session.resume()
        _ = await candles.next()
        await setup.prices[0].send(trade)
        _ = await freshPrice(setup.session)

        await setup.session.pause()

        await setup.prices[0].closed()
        await setup.candles[0].closed()
        #expect(await setup.session.priceForTrade() == nil)
    }

    @Test(.timeLimit(.minutes(1)))
    func aPausedSessionStopsRetrying() async {
        let setup = Setup([.status(500), ok], candles: unreachable())
        var waits = setup.gate.waits.makeAsyncIterator()
        await setup.session.resume()
        #expect(await waits.next() != nil)

        await setup.session.pause()
        await setup.gate.open()
        await setup.session.candleSync.load?.value

        #expect(await setup.transport.requests.count == 1)
    }

    @Test(.timeLimit(.minutes(1)))
    func resumingAllowsTradingOnlyAfterANewPrice() async {
        let setup = Setup()
        await setup.session.resume()
        await setup.prices[0].send(trade)
        #expect(await freshPrice(setup.session))
        await setup.session.pause()

        await setup.session.resume()
        #expect(await setup.session.priceForTrade() == nil)
        await setup.prices[1].send(trade)
        #expect(await freshPrice(setup.session))

        #expect(await setup.session.priceForTrade()?.price == 50000)
    }
    @Test(.timeLimit(.minutes(1)))
    func anotherIntervalLoadsItsOwnHistoryAndReplacesTheCandleSocket() async {
        let setup = Setup()
        var candles = setup.session.candles.makeAsyncIterator()
        await setup.session.resume()
        _ = await candles.next()

        await setup.session.select(.fiveMinutes)

        await setup.candles[0].closed()
        while let set = await candles.next(), set.interval != .fiveMinutes {}
        let asked = await setup.transport.requests.last?.url?.query() ?? ""
        #expect(asked.contains("interval=5m"))
    }

    @Test(.timeLimit(.minutes(1)))
    func aHistoryThatArrivesAfterTheSwitchIsNotShown() async {
        let setup = Setup(candles: unreachable(), held: true)
        var candles = setup.session.candles.makeAsyncIterator()
        await setup.session.resume()
        while await setup.transport.requests.count < 1 {
            await Task.yield()
        }

        await setup.session.select(.fiveMinutes)
        await setup.transport.release()

        #expect(await candles.next()?.interval == .fiveMinutes)
    }

    @Test(.timeLimit(.minutes(1)))
    func savedCandlesAreShownWhenGoingBackToAnInterval() async {
        // One candle socket for each switch.
        let sockets = unreachable() + unreachable()
        let setup = Setup([ok, ok, .status(500)], candles: sockets)
        var candles = setup.session.candles.makeAsyncIterator()
        await setup.session.resume()
        _ = await candles.next()
        await setup.session.select(.fiveMinutes)
        _ = await candles.next()

        await setup.session.select(.oneMinute)

        let shown = await candles.next()
        #expect(shown?.interval == .oneMinute)
        #expect(shown?.candles.count == 3)
    }

    @Test(.timeLimit(.minutes(1)))
    func choosingAnIntervalWhilePausedWaitsForResume() async {
        let setup = Setup(candles: unreachable())
        var candles = setup.session.candles.makeAsyncIterator()

        await setup.session.select(.oneHour)
        #expect(await setup.transport.requests.isEmpty)
        await setup.session.resume()

        #expect(await candles.next()?.interval == .oneHour)
    }
}
