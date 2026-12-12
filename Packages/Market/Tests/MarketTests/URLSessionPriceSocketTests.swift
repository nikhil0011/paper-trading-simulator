import Foundation
import Testing

@testable import Market

private struct Aborted: Error {}

struct URLSessionPriceSocketTests {
    @Test(arguments: [(nil, true), (Aborted(), false)] as [((any Error & Sendable)?, Bool)])
    func thePingReplyDecidesTheConnection(error: (any Error & Sendable)?, answered: Bool) async {
        let result = await URLSessionPriceSocket.isAnswered { reply in
            reply(error)
        }

        #expect(result == answered)
    }

    // iOS can call the reply again when the socket is closed after a network drop.
    @Test func aSecondPingReplyIsIgnored() async {
        let result = await URLSessionPriceSocket.isAnswered { reply in
            reply(nil)
            reply(Aborted())
        }

        #expect(result)
    }
}
