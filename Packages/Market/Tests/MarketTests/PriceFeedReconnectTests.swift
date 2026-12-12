import Foundation
import Testing

@testable import Market

private func backoff(cap: Duration = .seconds(30), jitter: Double = 1) -> Backoff {
    Backoff(base: .seconds(1), cap: cap, jitter: { jitter })
}

private func feed(
    _ sockets: [FakeSocket],
    _ pauses: Pauses,
    backoff: Backoff = backoff()
) -> PriceFeed {
    let source = SocketSource(sockets)
    return PriceFeed(
        makeSocket: { await source.next() },
        backoff: backoff,
        pauseBeforeRetry: { await pauses.add($0) }
    )
}

private func firstMessage(of feed: PriceFeed) async {
    var messages = feed.messages.makeAsyncIterator()
    _ = await messages.next()
}

struct BackoffTests {
    @Test func theWaitDoublesWithEachFailure() {
        let waits = (0..<4).map { backoff().delay(forFailures: $0) }

        #expect(waits == [.seconds(1), .seconds(2), .seconds(4), .seconds(8)])
    }

    @Test func theWaitStopsGrowingAtTheCap() {
        let waits = (0..<5).map { backoff(cap: .seconds(4)).delay(forFailures: $0) }

        #expect(waits == [.seconds(1), .seconds(2), .seconds(4), .seconds(4), .seconds(4)])
    }

    @Test func jitterShortensTheWaitButNeverPastTheCap() {
        let shortest = backoff(cap: .seconds(4), jitter: 0).delay(forFailures: 9)
        let longest = backoff(cap: .seconds(4), jitter: 1).delay(forFailures: 9)

        #expect(shortest == .seconds(2))
        #expect(longest == .seconds(4))
    }

    @Test func aHugeNumberOfFailuresDoesNotOverflow() {
        #expect(backoff(cap: .seconds(60)).delay(forFailures: 10_000) == .seconds(60))
    }
}

struct PriceFeedReconnectTests {
    @Test func eachFailedConnectionWaitsLongerBeforeTheNextTry() async {
        let pauses = Pauses()
        let working = FakeSocket()
        let sockets = [FakeSocket(connects: false), FakeSocket(connects: false), working]
        let feed = feed(sockets, pauses)
        await working.send("up")

        await feed.start()
        await firstMessage(of: feed)

        #expect(await pauses.all == [.seconds(1), .seconds(2)])
    }

    @Test func aDroppedConnectionIsReplacedAndMessagesKeepComing() async {
        let first = FakeSocket()
        let second = FakeSocket()
        let feed = feed([first, second], Pauses())
        await first.send("before")
        await first.drop()
        await second.send("after")

        await feed.start()
        var messages = feed.messages.makeAsyncIterator()

        #expect(await messages.next()?.data == Data("before".utf8))
        #expect(await messages.next()?.data == Data("after".utf8))
    }

    @Test func aMessageResetsTheWaitBackToTheStart() async {
        let pauses = Pauses()
        let healthy = FakeSocket()
        let working = FakeSocket()
        let sockets = [healthy, FakeSocket(connects: false), working]
        let feed = feed(sockets, pauses)
        await healthy.send("up")
        await healthy.drop()
        await working.send("up again")

        await feed.start()
        await firstMessage(of: feed)

        #expect(await pauses.all == [.seconds(1), .seconds(2)])
    }

    @Test func aConnectionThatNeverDeliversKeepsGrowingTheWait() async {
        let pauses = Pauses()
        let working = FakeSocket()
        let silent = [FakeSocket(), FakeSocket(), FakeSocket()]
        for socket in silent {
            await socket.drop()
        }
        let feed = feed(silent + [working], pauses)
        await working.send("up")

        await feed.start()
        await firstMessage(of: feed)

        #expect(await pauses.all == [.seconds(1), .seconds(2), .seconds(4)])
    }

    @Test func theStateFollowsADropAndTheReturn() async {
        let first = FakeSocket()
        let second = FakeSocket()
        let feed = feed([first, second], Pauses())
        await first.send("up")
        await first.drop()
        await second.send("up again")

        await feed.start()
        var states = feed.states.makeAsyncIterator()
        var seen: [ConnectionState] = []
        while seen.last != .connected || seen.count < 4, let next = await states.next() {
            seen.append(next)
        }

        #expect(seen == [.connecting, .connected, .reconnecting(attempt: 1), .connected])
    }

    @Test func stoppingEndsTheLoopAndOpensNoNewConnection() async {
        let socket = FakeSocket()
        let source = SocketSource([socket, FakeSocket()])
        let feed = PriceFeed(
            makeSocket: { await source.next() },
            backoff: backoff(),
            pauseBeforeRetry: { _ in }
        )
        await socket.send("up")
        await feed.start()
        await firstMessage(of: feed)

        await feed.stop()

        #expect(await source.madeCount == 1)
        #expect(await socket.closeCount == 1)
    }
}
