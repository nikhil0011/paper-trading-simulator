import Foundation
import Model
import Testing

@testable import Market

func kline(
    minute: Int,
    close: String = "100",
    closed: Bool = false,
    high: String = "110",
    event: String = "kline",
    symbol: String = "BTCUSDT",
    interval: String = "1m"
) -> Data {
    let open = minute * 60_000
    return Data(
        """
        {"e":"\(event)","E":\(open),"s":"\(symbol)","k":{"t":\(open),"T":\(open + 59_999),\
        "s":"\(symbol)","i":"\(interval)","o":"100","c":"\(close)","h":"\(high)","l":"90",\
        "v":"2","x":\(closed),"L":1,"V":"1"}}
        """.utf8
    )
}

private func loader(time: SteppingTime = SteppingTime()) -> CandleLoader {
    let transport = FakeTransport([.status(200, body: klineBody(0..<3)), .status(500)])
    let client = RESTClient(transport: transport) { _ in }
    return CandleLoader(service: CandleService(client: client), time: time)
}

private func live(_ loader: CandleLoader, _ replies: [Data]) async -> [CandleSet] {
    var all: [CandleSet] = []
    for data in replies {
        if let set = await loader.add(data, for: .btcUSD, interval: .oneMinute) {
            all.append(set)
        }
    }
    return all
}

struct LiveCandleTests {
    @Test func aLiveCandleUpdatesTheFormingOne() async {
        let loader = loader()
        _ = await updates(loader, .remoteOnly)

        let all = await live(loader, [kline(minute: 2, close: "105")])

        #expect(all.last?.candles.count == 3)
        #expect(all.last?.candles.last?.close == 105)
        #expect(all.last?.candles.last?.isForming == true)
    }

    @Test func theCandleAfterAClosedOneKeepsIt() async {
        let loader = loader()
        _ = await updates(loader, .remoteOnly)

        let all = await live(
            loader,
            [kline(minute: 2, close: "105", closed: true), kline(minute: 3)]
        )

        let candles = all.last?.candles ?? []
        #expect(candles.count == 4)
        #expect(candles.dropLast().last?.close == 105)
        #expect(candles.dropLast().last?.isForming == false)
    }

    @Test func aClosedCandleIsNotReopened() async {
        let loader = loader()
        _ = await updates(loader, .remoteOnly)

        let all = await live(
            loader,
            [kline(minute: 2, close: "105", closed: true), kline(minute: 2, close: "99")]
        )

        #expect(all.last?.candles.last?.close == 105)
        #expect(all.last?.candles.last?.isForming == false)
    }

    @Test(arguments: [
        Data("not json".utf8),
        kline(minute: 2, event: "trade"),
        kline(minute: 2, symbol: "ETHUSDT"),
        kline(minute: 2, interval: "5m"),
        kline(minute: 2, close: "1e2"),
        kline(minute: 2, close: "105", high: "101"),
    ])
    func aBadCandleMessageChangesNothing(data: Data) async {
        let loader = loader()
        _ = await updates(loader, .remoteOnly)

        let all = await live(loader, [data])

        #expect(all.isEmpty)
    }

    @Test(.timeLimit(.minutes(1)))
    func aSlowReaderGetsOnlyTheNewestCandles() async {
        let sync = CandleSync(loader: loader(), interval: .oneMinute) { _ in }
        await sync.loadOverREST()
        await sync.load?.value

        await sync.mergeLiveCandle(kline(minute: 3))

        var candles = sync.candles.makeAsyncIterator()
        #expect(await candles.next()?.candles.count == 4)
    }

    @Test func liveCandlesWaitForTheHistory() async {
        let all = await live(loader(), [kline(minute: 2)])

        #expect(all.isEmpty)
    }

    @Test func liveCandlesAreSavedWithoutResettingTheCacheAge() async {
        let time = SteppingTime()
        let loader = loader(time: time)
        _ = await updates(loader, .remoteOnly)
        time.advance(by: .seconds(90))
        _ = await live(loader, [kline(minute: 3)])

        let all = await updates(loader, .cacheThenRemote)

        guard case .cached(let cached, let age) = all.first else {
            Issue.record("Not from the cache")
            return
        }
        #expect(cached.candles.count == 4)
        #expect(age == .seconds(90))
    }
}
