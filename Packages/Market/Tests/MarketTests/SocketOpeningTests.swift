import Foundation
import Testing

@testable import Market

private func unstartedTask() -> URLSessionWebSocketTask {
    URLSession.shared.webSocketTask(with: ExchangeEndpoints.binance.tradeStream(for: .btcUSD))
}

struct SocketOpeningTests {
    @Test(.timeLimit(.minutes(1)))
    func anOpenedSocketIsConnected() async {
        let opening = SocketOpening()

        opening.urlSession(.shared, webSocketTask: unstartedTask(), didOpenWithProtocol: nil)

        #expect(await opening.isOpen())
    }

    @Test(.timeLimit(.minutes(1)))
    func aSocketThatEndsBeforeOpeningIsNotConnected() async {
        let opening = SocketOpening()

        opening.urlSession(.shared, task: unstartedTask(), didCompleteWithError: nil)

        #expect(await !opening.isOpen())
    }

    @Test(.timeLimit(.minutes(1)))
    func anEndAfterOpeningDoesNotUndoTheConnection() async {
        let opening = SocketOpening()
        let task = unstartedTask()

        opening.urlSession(.shared, webSocketTask: task, didOpenWithProtocol: nil)
        opening.urlSession(.shared, task: task, didCompleteWithError: URLError(.cancelled))

        #expect(await opening.isOpen())
    }
}
