import Foundation
import Testing

@testable import Market

private func backoff(cap: Duration = .seconds(30), jitter: Double = 1) -> Backoff {
    Backoff(base: .seconds(1), cap: cap, jitter: { jitter })
}

private func feed(
    _ sockets: [FakeSocket],
    _ pauses: Pauses,
    time: SteppingTime = SteppingTime()
) -> SocketFeed {
    let source = SocketSource(sockets)
    return SocketFeed(
        makeSocket: { await source.next() },
        backoff: backoff(),
        time: time,
        pauseBeforeRetry: { await pauses.add($0) }
    )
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

struct SocketFeedReconnectTests {
    @Test(.timeLimit(.minutes(1)))
    func eachFailedConnectionWaitsLongerBeforeTheNextTry() async {
        let pauses = Pauses()
        let working = FakeSocket()
        let sockets = [FakeSocket(connects: false), FakeSocket(connects: false), working]
        await working.send("up")

        var events = feed(sockets, pauses).events().makeAsyncIterator()
        _ = await events.nextMessage()

        #expect(await pauses.all == [.seconds(1), .seconds(2)])
    }

    @Test(.timeLimit(.minutes(1)))
    func aDroppedConnectionIsReplacedAndMessagesKeepComing() async {
        let first = FakeSocket()
        let second = FakeSocket()
        await first.send("before")
        await first.drop()
        await second.send("after")

        var events = feed([first, second], Pauses()).events().makeAsyncIterator()

        #expect(await events.nextMessage() == "before")
        #expect(await events.nextMessage() == "after")
    }

    @Test(.timeLimit(.minutes(1)), arguments: [(29, [1, 2]), (30, [1, 1])])
    func onlyAConnectionThatStayedUpResetsTheWait(seconds: Int, waits: [Int]) async {
        let pauses = Pauses()
        let time = SteppingTime()
        let lasting = FakeSocket()
        let working = FakeSocket()
        let sockets = [FakeSocket(connects: false), lasting, working]
        var events = feed(sockets, pauses, time: time).events().makeAsyncIterator()
        while let state = await events.nextState(), state != .connected {}

        time.advance(by: .seconds(seconds))
        await lasting.drop()
        await working.send("up again")
        _ = await events.nextMessage()

        #expect(await pauses.all == waits.map { .seconds($0) })
    }

    @Test(.timeLimit(.minutes(1)))
    func theStateFollowsADropAndTheReturn() async {
        let first = FakeSocket()
        let second = FakeSocket()
        await first.drop()

        var events = feed([first, second], Pauses()).events().makeAsyncIterator()
        var seen: [ConnectionState] = []
        while seen.count < 4, let next = await events.nextState() {
            seen.append(next)
        }

        #expect(seen == [.connecting, .connected, .reconnecting(attempt: 1), .connected])
    }
}
