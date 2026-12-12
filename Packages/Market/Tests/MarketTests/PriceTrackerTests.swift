import Foundation
import Model
import Testing

@testable import Market

private func trade(price: String = "50000") -> Data {
    Data("{\"e\":\"trade\",\"s\":\"BTCUSDT\",\"p\":\"\(price)\"}".utf8)
}

private func message(_ data: Data, at time: SteppingTime) -> SocketFeed.ReceivedMessage {
    SocketFeed.ReceivedMessage(data: data, receivedAt: time.now)
}

private func snapshot(_ price: Decimal, at time: SteppingTime) -> PriceSnapshot {
    PriceSnapshot(price: price, receivedAt: time.now)
}

/// Holds each pause until the test rings, so no test waits for real time.
private actor Alarm {
    nonisolated let waits: AsyncStream<Duration>
    private var sleeper: AsyncStream<Void>.Continuation?
    private let waitOutput: AsyncStream<Duration>.Continuation

    init() {
        (waits, waitOutput) = AsyncStream.makeStream(of: Duration.self)
    }

    func pause(_ duration: Duration) async {
        let (ring, continuation) = AsyncStream.makeStream(of: Void.self)
        sleeper = continuation
        waitOutput.yield(duration)
        for await _ in ring {
            return
        }
    }

    func ring() {
        sleeper?.yield()
    }
}

private func makeTracker(_ time: SteppingTime, _ alarm: Alarm) -> PriceTracker {
    PriceTracker(time: time) {
        await alarm.pause($0)
    }
}

struct PriceTrackerTests {
    private let time = SteppingTime()
    private let alarm = Alarm()

    @Test(.timeLimit(.minutes(1)))
    func aNewListenerIsToldThereIsNoPriceYet() async {
        let tracker = makeTracker(time, alarm)
        var states = tracker.states.makeAsyncIterator()

        #expect(await states.next() == .noPrice)
        #expect(await tracker.latest == nil)
        #expect(await tracker.isStale)
    }

    @Test(.timeLimit(.minutes(1)))
    func everyNewPriceIsPublishedWhileTheFeedStaysFresh() async {
        let tracker = makeTracker(time, alarm)
        var states = tracker.states.makeAsyncIterator()
        _ = await states.next()

        await tracker.receive(message(trade(), at: time))
        #expect(await states.next() == .fresh(snapshot(50000, at: time)))
        time.advance(by: .seconds(1))
        await tracker.receive(message(trade(price: "50100"), at: time))

        #expect(await states.next() == .fresh(snapshot(50100, at: time)))
    }

    @Test(.timeLimit(.minutes(1)))
    func aSlowListenerGetsOnlyTheNewestState() async {
        let tracker = makeTracker(time, alarm)

        await tracker.receive(message(trade(), at: time))
        await tracker.receive(message(trade(price: "50100"), at: time))
        var states = tracker.states.makeAsyncIterator()

        #expect(await states.next() == .fresh(snapshot(50100, at: time)))
    }

    @Test func anAcceptedPriceIsKeptWithTheTimeTheDeviceReceivedIt() async {
        let tracker = makeTracker(time, alarm)

        let arrived = message(trade(), at: time)
        let arrival = time.now
        time.advance(by: .seconds(2))

        await tracker.receive(arrived)

        #expect(await tracker.latest == PriceSnapshot(price: 50000, receivedAt: arrival))
        #expect(await !tracker.isStale)
    }

    @Test func aRejectedMessageIsCountedAndTheLastPriceStays() async {
        let tracker = makeTracker(time, alarm)
        await tracker.receive(message(trade(), at: time))

        await tracker.receive(message(trade(price: "5"), at: time))
        await tracker.receive(message(Data("hello".utf8), at: time))

        #expect(await tracker.droppedCount == 2)
        #expect(await tracker.latest?.price == 50000)
    }

    @Test func aRejectedMessageDoesNotMakeAnOldPriceFresh() async {
        let tracker = makeTracker(time, alarm)
        await tracker.receive(message(trade(), at: time))
        time.advance(by: .seconds(6))

        await tracker.receive(message(Data("hello".utf8), at: time))

        #expect(await tracker.isStale)
    }

    @Test(.timeLimit(.minutes(1)))
    func aPriceAlreadyTooOldWhenHandledIsReportedStale() async {
        let tracker = makeTracker(time, alarm)
        var states = tracker.states.makeAsyncIterator()
        let delayed = message(trade(), at: time)
        let arrival = snapshot(50000, at: time)
        time.advance(by: .seconds(6))

        await tracker.receive(delayed)

        #expect(await states.next() == .stale(arrival))
    }

    @Test(.timeLimit(.minutes(1)))
    func aSilentFeedIsReportedStaleWithItsLastPrice() async {
        let tracker = makeTracker(time, alarm)
        var states = tracker.states.makeAsyncIterator()
        var waits = alarm.waits.makeAsyncIterator()
        _ = await states.next()
        let last = snapshot(50000, at: time)

        await tracker.receive(message(trade(), at: time))
        #expect(await states.next() == .fresh(last))
        #expect(await waits.next() == .milliseconds(5001))
        time.advance(by: .milliseconds(5001))
        await alarm.ring()

        #expect(await states.next() == .stale(last))
    }

    @Test func aNewerPriceExtendsTheWait() async {
        let tracker = makeTracker(time, alarm)
        var waits = alarm.waits.makeAsyncIterator()
        await tracker.receive(message(trade(), at: time))
        _ = await waits.next()
        time.advance(by: .seconds(3))
        await tracker.receive(message(trade(), at: time))
        time.advance(by: .seconds(3))

        await alarm.ring()

        #expect(await waits.next() == .milliseconds(2001))
        #expect(await !tracker.isStale)
    }

    @Test(.timeLimit(.minutes(1)))
    func aNewPriceAfterSilenceIsReportedFreshAgain() async {
        let tracker = makeTracker(time, alarm)
        var states = tracker.states.makeAsyncIterator()
        var waits = alarm.waits.makeAsyncIterator()
        _ = await states.next()
        await tracker.receive(message(trade(), at: time))
        _ = await states.next()
        _ = await waits.next()
        time.advance(by: .seconds(6))
        await alarm.ring()
        _ = await states.next()

        await tracker.receive(message(trade(), at: time))

        #expect(await states.next() == .fresh(snapshot(50000, at: time)))
        #expect(await waits.next() == .milliseconds(5001))
    }

    @Test(.timeLimit(.minutes(1)))
    func aLostConnectionMakesTheLastPriceStaleAtOnce() async {
        let tracker = makeTracker(time, alarm)
        var states = tracker.states.makeAsyncIterator()
        _ = await states.next()
        await tracker.receive(message(trade(), at: time))
        _ = await states.next()

        await tracker.connectionLost()

        #expect(await states.next() == .stale(snapshot(50000, at: time)))
        #expect(await tracker.isStale)
        #expect(await tracker.freshPrice() == nil)
    }

    @Test func aBigMoveWhileDisconnectedIsAccepted() async {
        let tracker = makeTracker(time, alarm)
        await tracker.receive(message(trade(), at: time))
        await tracker.connectionLost()

        await tracker.receive(message(trade(price: "60000"), at: time))

        #expect(await tracker.freshPrice()?.price == 60000)
    }
}
