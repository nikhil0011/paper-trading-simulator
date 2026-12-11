import Foundation

/// Why a request to the exchange failed.
public enum RESTError: Error, Equatable, Sendable {
    case offline
    case transport(URLError.Code)
    case server(status: Int)
    case rateLimited(retryAfter: Duration?)
    case decoding
}
