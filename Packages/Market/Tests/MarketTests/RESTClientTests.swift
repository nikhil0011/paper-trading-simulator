import Foundation
import Testing

@testable import Market

private let candles = URL(string: "https://example.com/candles?interval=1m")!
private let hourly = URL(string: "https://example.com/candles?interval=1h")!

private func client(_ transport: FakeTransport, _ pauses: Pauses = Pauses()) -> RESTClient {
    RESTClient(transport: transport) { await pauses.add($0) }
}

private func slowDown(_ seconds: String? = nil) -> Reply {
    .status(429, headers: seconds.map { ["Retry-After": $0] } ?? [:])
}

struct RESTResponseTests {
    @Test func aSuccessfulResponseReturnsItsBody() async throws {
        let transport = FakeTransport([.status(200, body: "ok")])

        let data = try await client(transport).data(from: candles)

        #expect(data == Data("ok".utf8))
        #expect(await transport.requests.map(\.url) == [candles])
    }

    @Test(arguments: [404, 418, 500])
    func aBadStatusIsAServerError(status: Int) async {
        let transport = FakeTransport([.status(status)])

        await #expect(throws: RESTError.server(status: status)) {
            try await client(transport).data(from: candles)
        }
        #expect(await transport.requests.count == 1)
    }

    @Test func noConnectionIsReportedAsOfflineAndNotRetried() async {
        let transport = FakeTransport([.failure(.notConnectedToInternet)])

        await #expect(throws: RESTError.offline) {
            try await client(transport).data(from: candles)
        }
        #expect(await transport.requests.count == 1)
    }

    @Test func anyOtherNetworkFailureIsATransportError() async {
        let transport = FakeTransport([.failure(.timedOut)])

        await #expect(throws: RESTError.transport(.timedOut)) {
            try await client(transport).data(from: candles)
        }
    }
}

struct RESTTimeoutTests {
    @Test func aRequestGivesUpAfterTenSeconds() async throws {
        let transport = FakeTransport([.status(200)])

        _ = try await client(transport).data(from: candles)

        #expect(await transport.requests.first?.timeoutInterval == 10)
    }

    @Test func theSessionCapsTheWholeRequestAndDoesNotWaitForANetwork() {
        let configuration = URLSessionTransport.configuration

        #expect(configuration.timeoutIntervalForRequest == 10)
        #expect(configuration.timeoutIntervalForResource == 10)
        #expect(!configuration.waitsForConnectivity)
    }
}

struct RESTRateLimitTests {
    @Test(arguments: [("3", 3), ("30", 30), ("0", 0)])
    func itWaitsAsLongAsTheServerAsksThenTriesAgain(header: String, seconds: Int) async throws {
        let transport = FakeTransport([slowDown(header), .status(200, body: "ok")])
        let pauses = Pauses()

        let data = try await client(transport, pauses).data(from: candles)

        #expect(data == Data("ok".utf8))
        #expect(await pauses.all == [.seconds(seconds)])
        #expect(await transport.requests.count == 2)
    }

    @Test func itTriesAgainOnlyOnce() async {
        let transport = FakeTransport([slowDown("3"), slowDown("5")])
        let pauses = Pauses()

        await #expect(throws: RESTError.rateLimited(retryAfter: .seconds(5))) {
            try await client(transport, pauses).data(from: candles)
        }
        #expect(await pauses.all == [.seconds(3)])
        #expect(await transport.requests.count == 2)
    }

    @Test func aWaitLongerThanThirtySecondsIsReportedAtOnce() async {
        let transport = FakeTransport([slowDown("31")])
        let pauses = Pauses()

        await #expect(throws: RESTError.rateLimited(retryAfter: .seconds(31))) {
            try await client(transport, pauses).data(from: candles)
        }
        #expect(await pauses.all.isEmpty)
        #expect(await transport.requests.count == 1)
    }

    @Test(arguments: [nil, "soon", "-5"])
    func withoutAUsableWaitItPausesOneSecond(header: String?) async throws {
        let transport = FakeTransport([slowDown(header), .status(200)])
        let pauses = Pauses()

        _ = try await client(transport, pauses).data(from: candles)

        #expect(await pauses.all == [.seconds(1)])
    }
}

/// Gives up after two seconds, so a broken client fails the test instead of hanging it.
private func waitUntil(_ condition: () async -> Bool) async throws {
    for _ in 0..<2_000 {
        if await condition() {
            return
        }
        try await Task.sleep(for: .milliseconds(1))
    }
    Issue.record("Timed out waiting")
}

struct RESTCoalescingTests {
    @Test func aSecondLoadOfTheSameURLJoinsTheFirst() async throws {
        let transport = FakeTransport([.status(200, body: "ok"), .status(200)], held: true)
        let client = client(transport)

        async let first = client.data(from: candles)
        try await waitUntil { await !transport.requests.isEmpty }
        async let second = client.data(from: candles)
        try await waitUntil { await client.sharedLoadCount == 1 }
        await transport.release()

        let bodies = try await [first, second]
        #expect(bodies == [Data("ok".utf8), Data("ok".utf8)])
        #expect(await transport.requests.count == 1)
    }

    @Test func aFailureReachesEveryoneWhoJoinedAndTheNextLoadTriesAgain() async throws {
        let transport = FakeTransport([.status(500), .status(200), .status(200)], held: true)
        let client = client(transport)

        let first = Task { try await client.data(from: candles) }
        try await waitUntil { await !transport.requests.isEmpty }
        let second = Task { try await client.data(from: candles) }
        try await waitUntil { await client.sharedLoadCount == 1 }
        await transport.release()

        await #expect(throws: RESTError.server(status: 500)) {
            try await first.value
        }
        await #expect(throws: RESTError.server(status: 500)) {
            try await second.value
        }
        _ = try await client.data(from: candles)
        #expect(await transport.requests.count == 2)
    }

    @Test func differentURLsAreLoadedSeparately() async throws {
        let transport = FakeTransport([.status(200), .status(200)], held: true)
        let client = client(transport)

        async let minute = client.data(from: candles)
        async let hour = client.data(from: hourly)
        try await waitUntil { await transport.requests.count == 2 }
        await transport.release()

        _ = try await [minute, hour]
        #expect(await client.sharedLoadCount == 0)
    }

    @Test func aFinishedLoadIsNotReused() async throws {
        let transport = FakeTransport([.status(200, body: "old"), .status(200, body: "new")])
        let client = client(transport)

        _ = try await client.data(from: candles)

        #expect(try await client.data(from: candles) == Data("new".utf8))
    }
}
