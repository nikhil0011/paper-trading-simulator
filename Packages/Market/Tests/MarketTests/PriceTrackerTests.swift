import Foundation
import Model
import Testing

@testable import Market

private func trade(price: String = "50000") -> Data {
    Data("{\"e\":\"trade\",\"s\":\"BTCUSDT\",\"p\":\"\(price)\"}".utf8)
}

private func message(_ data: Data, at time: SteppingTime) -> PriceFeed.ReceivedMessage {
    PriceFeed.ReceivedMessage(data: data, receivedAt: time.now)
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

    @Test func thereIsNoFreshPriceBeforeTheFirstMessage() async {
        let tracker = makeTracker(time, alarm)

        #expect(await tracker.latest == nil)
        #expect(await tracker.isStale)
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

    @Test(.timeLimit(.minutes(1)))
    func aPriceAlreadyTooOldWhenHandledIsReportedStale() async {
        let tracker = makeTracker(time, alarm)
        var freshness = tracker.freshness.makeAsyncIterator()
        await tracker.receive(message(trade(), at: time))
        #expect(await freshness.next() == .fresh)
        let delayed = message(trade(), at: time)
        time.advance(by: .seconds(6))

        await tracker.receive(delayed)

        #expect(await freshness.next() == .stale)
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

    @Test func aSilentFeedIsReportedStaleOnceThePriceIsTooOld() async {
        let tracker = makeTracker(time, alarm)
        var freshness = tracker.freshness.makeAsyncIterator()
        var waits = alarm.waits.makeAsyncIterator()

        await tracker.receive(message(trade(), at: time))
        #expect(await freshness.next() == .fresh)
        #expect(await waits.next() == .milliseconds(5001))

        time.advance(by: .milliseconds(5001))
        await alarm.ring()

        #expect(await freshness.next() == .stale)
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

    @Test func aNewPriceAfterSilenceIsReportedFreshAgain() async {
        let tracker = makeTracker(time, alarm)
        var freshness = tracker.freshness.makeAsyncIterator()
        var waits = alarm.waits.makeAsyncIterator()
        await tracker.receive(message(trade(), at: time))
        _ = await freshness.next()
        _ = await waits.next()
        time.advance(by: .seconds(6))
        await alarm.ring()
        _ = await freshness.next()

        await tracker.receive(message(trade(), at: time))

        #expect(await freshness.next() == .fresh)
        #expect(await waits.next() == .milliseconds(5001))
    }

    @Test func messagesFromAStreamAreTracked() async {
        let tracker = makeTracker(time, alarm)
        let (messages, output) = AsyncStream.makeStream(of: PriceFeed.ReceivedMessage.self)
        output.yield(message(trade(), at: time))
        output.yield(message(trade(price: "50100"), at: time))
        output.finish()

        await tracker.follow(messages)

        #expect(await tracker.latest?.price == 50100)
    }
}
