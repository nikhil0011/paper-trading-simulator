import Foundation

@testable import Market

struct Reply {
    let result: Result<(status: Int, headers: [String: String], body: Data), URLError>

    static func status(
        _ status: Int,
        headers: [String: String] = [:],
        body: String = ""
    ) -> Reply {
        Reply(result: .success((status, headers, Data(body.utf8))))
    }

    static func failure(_ code: URLError.Code) -> Reply {
        Reply(result: .failure(URLError(code)))
    }
}

/// Answers from a list. While held, requests wait until `release()`.
actor FakeTransport: HTTPTransport {
    private(set) var requests: [URLRequest] = []
    private var replies: [Reply]
    private var isHeld: Bool
    private var waiting: [CheckedContinuation<Void, Never>] = []

    init(_ replies: [Reply], held: Bool = false) {
        self.replies = replies
        isHeld = held
    }

    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        requests.append(request)
        // Running out is an extra request: fail the test instead of crashing the run.
        let reply = replies.isEmpty ? .failure(.resourceUnavailable) : replies.removeFirst()
        if isHeld {
            await withCheckedContinuation { waiting.append($0) }
        }
        let answer = try reply.result.get()
        let response = HTTPURLResponse(
            url: request.url!,
            statusCode: answer.status,
            httpVersion: nil,
            headerFields: answer.headers
        )!
        return (answer.body, response)
    }

    func release() {
        isHeld = false
        for continuation in waiting {
            continuation.resume()
        }
        waiting = []
    }
}

/// Records every pause instead of waiting.
actor Pauses {
    private(set) var all: [Duration] = []

    func add(_ pause: Duration) {
        all.append(pause)
    }
}
