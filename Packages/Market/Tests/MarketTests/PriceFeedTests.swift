import Foundation
import Testing

@testable import Market

private func text(_ data: Data?) -> String? {
    data.flatMap { String(data: $0, encoding: .utf8) }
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
