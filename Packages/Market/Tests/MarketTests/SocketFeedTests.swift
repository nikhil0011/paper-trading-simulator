import Foundation
import Testing

@testable import Market

private func drain(_ feed: SocketFeed) -> Task<Void, Never> {
    Task {
        for await _ in feed.events() {}
    }
}

struct SocketFeedConnectionTests {
    @Test(.timeLimit(.minutes(1)))
    func theReaderIsToldItIsConnectedBeforeAnyMessage() async {
        let socket = FakeSocket()
        let feed = SocketFeed { socket }
        await socket.send("first")
        await socket.send("second")

        var events = feed.events().makeAsyncIterator()

        #expect(await events.nextState() == .connecting)
        #expect(await events.nextState() == .connected)
        #expect(await events.nextMessage() == "first")
        #expect(await events.nextMessage() == "second")
        #expect(await socket.connectCount == 1)
    }

    @Test(.timeLimit(.minutes(1)))
    func aMessageKeepsTheTimeItArrivedHoweverLateItIsRead() async {
        let time = SteppingTime()
        let arrival = time.now
        let socket = FakeSocket()
        let source = SocketSource([socket, FakeSocket()])
        let feed = SocketFeed(
            makeSocket: { await source.next() },
            backoff: .standard,
            time: time,
            pauseBeforeRetry: { _ in }
        )
        await socket.send("first")
        var events = feed.events().makeAsyncIterator()
        _ = await events.nextState()
        _ = await events.nextState()
        await socket.drop()
        var seen: [SocketFeed.Event] = []
        while seen.count < 2, let event = await events.next() {
            seen.append(event)
        }

        time.advance(by: .seconds(10))

        guard case .message(let message) = seen.first else {
            Issue.record("No message")
            return
        }
        #expect(message.receivedAt == arrival)
    }

    @Test(.timeLimit(.minutes(1)))
    func aReaderThatStopsClosesTheSocket() async {
        let socket = FakeSocket()
        let feed = SocketFeed { socket }
        let (connected, signal) = AsyncStream.makeStream(of: Void.self)
        let reader = Task {
            for await event in feed.events() {
                if case .state(.connected) = event {
                    signal.yield()
                }
            }
        }
        var waiting = connected.makeAsyncIterator()
        _ = await waiting.next()

        reader.cancel()

        await socket.closed()
        #expect(await socket.closeCount >= 1)
    }

    @Test(.timeLimit(.minutes(1)))
    func stoppingWhileConnectingClosesTheSocketAtOnce() async {
        let slow = SlowSocket()
        let reader = drain(SocketFeed { slow })
        var connecting = slow.connecting.makeAsyncIterator()
        _ = await connecting.next()

        reader.cancel()

        var closing = slow.closing.makeAsyncIterator()
        _ = await closing.next()
        await slow.release()
    }

    @Test(.timeLimit(.minutes(1)))
    func anOldReaderNeverClosesTheSocketOfANewOne() async {
        let slow = SlowSocket()
        let next = FakeSocket()
        let source = Sockets([slow, next])
        let feed = SocketFeed { await source.next() }
        let old = drain(feed)
        var connecting = slow.connecting.makeAsyncIterator()
        _ = await connecting.next()
        old.cancel()
        await next.send("up")
        var events = feed.events().makeAsyncIterator()
        _ = await events.nextMessage()

        await slow.release()
        var closing = slow.closing.makeAsyncIterator()
        _ = await closing.next()
        _ = await closing.next()

        #expect(await next.closeCount == 0)
    }
}

private actor Sockets {
    private var sockets: [any PriceSocket]

    init(_ sockets: [any PriceSocket]) {
        self.sockets = sockets
    }

    func next() -> any PriceSocket {
        sockets.removeFirst()
    }
}
