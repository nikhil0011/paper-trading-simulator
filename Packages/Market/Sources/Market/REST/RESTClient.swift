import Foundation
import Model

private typealias LoadResult = Result<Data, RESTError>
private typealias Load = Task<LoadResult, Never>

/// Every REST call goes through this. Create one and share it: each instance only knows
/// about its own loads.
public actor RESTClient {
    // Read by tests, to know a second caller has joined before they answer the first.
    private(set) var sharedLoadCount = 0
    private var loadsInProgress: [URL: Load] = [:]
    private let transport: any HTTPTransport
    private let retryPolicy: RetryPolicy
    private let sleep: Sleep
    private let logger = makeLogger(category: "Market")

    public init() {
        self.init(transport: URLSessionTransport())
    }

    init(
        transport: any HTTPTransport,
        retryPolicy: RetryPolicy = .standard,
        sleep: @escaping Sleep = taskSleep
    ) {
        self.transport = transport
        self.retryPolicy = retryPolicy
        self.sleep = sleep
    }

    public func data(from url: URL) async throws(RESTError) -> Data {
        if let loadInProgress = loadsInProgress[url] {
            sharedLoadCount += 1
            return try await loadInProgress.value.get()
        }
        let newLoad = Task {
            await self.loadWithRetries(url)
        }
        loadsInProgress[url] = newLoad
        defer {
            loadsInProgress[url] = nil
        }
        return try await newLoad.value.get()
    }
}

extension RESTClient {
    private func loadWithRetries(_ url: URL) async -> LoadResult {
        var retries = 0
        while true {
            do throws(RESTError) {
                return .success(try await sendOnce(url))
            } catch {
                guard
                    case .rateLimited(let asked) = error,
                    let delay = retryPolicy.wait(forServerDelay: asked, retriesSoFar: retries)
                else {
                    return .failure(error)
                }
                do {
                    try await sleep(delay)
                } catch {
                    return .failure(.transport(.cancelled))
                }
                retries += 1
            }
        }
    }

    private func sendOnce(_ url: URL) async throws(RESTError) -> Data {
        var request = URLRequest(url: url)
        request.timeoutInterval = URLSessionTransport.timeout
        let started = ContinuousClock.now
        let data: Data
        let response: HTTPURLResponse
        do {
            (data, response) = try await transport.send(request)
        } catch {
            let failure = Self.failure(from: error)
            log(url, "failed: \(failure)", since: started)
            throw failure
        }
        log(url, "status \(response.statusCode)", since: started)
        try check(response)
        return data
    }

    private func check(_ response: HTTPURLResponse) throws(RESTError) {
        switch response.statusCode {
        case 200..<300:
            return
        case 429:
            throw .rateLimited(retryAfter: Self.retryAfter(response))
        default:
            throw .server(status: response.statusCode)
        }
    }

    private func log(_ url: URL, _ outcome: String, since started: ContinuousClock.Instant) {
        let elapsed = started.duration(to: .now)
        logger.debug("GET \(url.path, privacy: .public) \(outcome, privacy: .public) \(elapsed)")
    }

    private static func failure(from error: any Error) -> RESTError {
        let code = (error as? URLError)?.code ?? .unknown
        return code == .notConnectedToInternet ? .offline : .transport(code)
    }

    private static func retryAfter(_ response: HTTPURLResponse) -> Duration? {
        guard
            let header = response.value(forHTTPHeaderField: "Retry-After"),
            let seconds = Int(header),
            seconds >= 0
        else {
            return nil
        }
        return .seconds(seconds)
    }
}
