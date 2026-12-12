import Foundation
import Testing

@testable import Market

private func text(_ message: PriceFeed.ReceivedMessage?) -> String? {
    message.flatMap { String(data: $0.data, encoding: .utf8) }
}

struct PriceFeedConnectionTests {
    @Test func messagesFromTheSocketReachTheFeedInOrder() async {
        let socket = FakeSocket()
        let feed = PriceFeed { socket }
        await socket.send("first")
        await socket.send("second")

        await feed.start()
        var messages = feed.messages.makeAsyncIterator()

        #expect(text(await messages.next()) == "first")
        #expect(text(await messages.next()) == "second")
        #expect(await socket.connectCount == 1)
    }

    @Test func aMessageKeepsTheTimeItArrivedHoweverLateItIsRead() async {
        let time = SteppingTime()
        let arrival = time.now
        let socket = FakeSocket()
        let source = SocketSource([socket, FakeSocket()])
        let feed = PriceFeed(
            makeSocket: { await source.next() },
            backoff: .standard,
            time: time,
            pauseBeforeRetry: { _ in }
        )
        await socket.send("first")
        await socket.drop()
        await feed.start()
        var states = feed.states.makeAsyncIterator()
        while let state = await states.next(), state != .reconnecting(attempt: 1) {}

        time.advance(by: .seconds(10))
        var messages = feed.messages.makeAsyncIterator()

        #expect(await messages.next()?.receivedAt == arrival)
    }

    @Test func stoppingTheFeedClosesTheSocket() async {
        let socket = FakeSocket()
        let feed = PriceFeed { socket }
        await socket.send("hello")
        await feed.start()
        var messages = feed.messages.makeAsyncIterator()
        _ = await messages.next()

        await feed.stop()

        #expect(await socket.closeCount == 1)
    }

    @Test func startingTwiceOpensOneConnection() async {
        let socket = FakeSocket()
        let source = SocketSource([socket, FakeSocket()])
        let feed = PriceFeed { await source.next() }
        await socket.send("hello")

        await feed.start()
        await feed.start()
        var messages = feed.messages.makeAsyncIterator()
        _ = await messages.next()

        #expect(await source.madeCount == 1)
    }
}
