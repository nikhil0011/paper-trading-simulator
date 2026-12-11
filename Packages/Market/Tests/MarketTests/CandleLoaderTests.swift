import Foundation
import Model
import Testing

@testable import Market

private struct Setup {
    let transport: FakeTransport
    let time = SteppingTime()
    let loader: CandleLoader

    init(_ replies: [Reply]) {
        transport = FakeTransport(replies)
        let client = RESTClient(transport: transport) { _ in }
        loader = CandleLoader(service: CandleService(client: client), time: time)
    }

    func fresh(_ updates: [CandleUpdate]) -> CandleSet? {
        for case .fresh(let set) in updates {
            return set
        }
        return nil
    }
}

private func ok(_ minutes: Range<Int>, high: String = "110", close: String = "100") -> Reply {
    .status(200, body: klineBody(minutes, high: high, close: close))
}

struct CandleLoaderTests {
    @Test func aRemoteLoadReturnsFreshCandles() async {
        let setup = Setup([ok(0..<3)])

        let all = await updates(setup.loader, .remoteOnly)

        #expect(all.count == 1)
        #expect(setup.fresh(all)?.candles.count == 3)
        #expect(await setup.transport.requests.count == 1)
    }

    @Test func aRemoteLoadSkipsTheCacheEvenWhenThereIsOne() async {
        let setup = Setup([ok(0..<3), ok(0..<4)])
        _ = await updates(setup.loader, .remoteOnly)

        let all = await updates(setup.loader, .remoteOnly)

        #expect(all.count == 1)
        #expect(setup.fresh(all)?.candles.count == 4)
    }

    @Test func theAgeCountsFromTheLastSuccessfulLoad() async {
        let setup = Setup([ok(0..<3), ok(0..<3), .status(500)])
        _ = await updates(setup.loader, .remoteOnly)
        setup.time.advance(by: .seconds(90))
        _ = await updates(setup.loader, .remoteOnly)
        setup.time.advance(by: .seconds(10))

        let all = await updates(setup.loader, .cacheThenRemote)

        guard case .cached(_, let age) = all.first else {
            Issue.record("Not from the cache")
            return
        }
        #expect(age == .seconds(10))
    }

    @Test func withNothingSavedCacheThenRemoteOnlyAnswersFresh() async {
        let setup = Setup([ok(0..<3)])

        let all = await updates(setup.loader, .cacheThenRemote)

        #expect(all.count == 1)
        #expect(setup.fresh(all) != nil)
    }

    @Test func cacheThenRemoteShowsWhatItHasFirstAndSaysHowOldItIs() async {
        let setup = Setup([ok(0..<3), ok(0..<4)])
        _ = await updates(setup.loader, .remoteOnly)
        setup.time.advance(by: .seconds(90))

        let all = await updates(setup.loader, .cacheThenRemote)

        guard case .cached(let cached, let age) = all.first else {
            Issue.record("The first update was not the cache")
            return
        }
        #expect(cached.candles.count == 3)
        #expect(age == .seconds(90))
        #expect(setup.fresh(all)?.candles.count == 4)
        #expect(all.count == 2)
    }

    @Test func aFailedLoadReportsTheErrorAndKeepsTheLastGoodCandles() async {
        let setup = Setup([ok(0..<3), .status(500), .status(500)])
        _ = await updates(setup.loader, .remoteOnly)

        let failed = await updates(setup.loader, .cacheThenRemote)
        let afterwards = await updates(setup.loader, .cacheThenRemote)

        #expect(failed.last == .failed(.server(status: 500)))
        #expect(failed.count == 2)
        guard case .cached(let kept, _) = afterwards.first else {
            Issue.record("The candles were lost")
            return
        }
        #expect(kept.candles.count == 3)
    }

    @Test func aFirstLoadThatFailsReportsOnlyTheError() async {
        let setup = Setup([.failure(.notConnectedToInternet)])

        let all = await updates(setup.loader, .cacheThenRemote)

        #expect(all == [.failed(.offline)])
    }

    @Test func aNewReplyIsMergedIntoWhatIsSaved() async {
        let setup = Setup([ok(0..<2, high: "120"), ok(1..<3, high: "115")])
        _ = await updates(setup.loader, .remoteOnly)

        let all = await updates(setup.loader, .remoteOnly)

        let candles = setup.fresh(all)?.candles ?? []
        #expect(candles.count == 3)
        #expect(candles.map(\.high) == [120, 115, 115])
    }

    @Test func eachSymbolAndIntervalHasItsOwnCache() async {
        let setup = Setup([ok(0..<3), .status(500)])
        _ = await updates(setup.loader, .remoteOnly, interval: .oneMinute)

        let other = await updates(setup.loader, .cacheThenRemote, interval: .oneHour)

        #expect(other == [.failed(.server(status: 500))])
    }

    @Test func aHoleBetweenWhatIsSavedAndTheNewRepliesIsFlagged() async {
        let setup = Setup([ok(0..<3), ok(10..<13), ok(11..<14)])
        let first = await updates(setup.loader, .remoteOnly)
        let second = await updates(setup.loader, .remoteOnly)
        let third = await updates(setup.loader, .remoteOnly)

        #expect(setup.fresh(first)?.hasGap == false)
        #expect(setup.fresh(second)?.hasGap == true)
        #expect(setup.fresh(third)?.hasGap == true)
    }

    @Test func onlyTheNewestThousandCandlesAreKept() async {
        let setup = Setup([ok(0..<500), ok(400..<900), ok(800..<1_300)])
        _ = await updates(setup.loader, .remoteOnly)
        _ = await updates(setup.loader, .remoteOnly)

        let all = await updates(setup.loader, .remoteOnly)

        let candles = setup.fresh(all)?.candles ?? []
        #expect(candles.count == 1_000)
        #expect(candles.first?.openTime == Date(timeIntervalSince1970: 300 * 60))
        #expect(candles.last?.openTime == Date(timeIntervalSince1970: 1_299 * 60))
    }
}
