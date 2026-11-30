import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

struct FeedResponse: Sendable {
    /// nil when the server said nothing has changed since the last fetch (HTTP 304).
    var feed: ParsedFeed?
    var finalURL: URL?
    var etag: String?
    var lastModified: String?
}

enum FeedFetcher {
    static let userAgent = "Satellite/1.0 (RSS reader)"
    /// Hard response-size caps so misconfigured feeds or binary URLs cannot exhaust memory.
    static let maxFeedBytes = 10 * 1024 * 1024
    static let maxPageBytes = 5 * 1024 * 1024

    /// Fetches and parses a feed. Passing the ETag and Last-Modified from the previous fetch lets
    /// the server answer "not modified" with no body, which is most refreshes for most feeds.
    static func fetch(_ url: URL, etag: String? = nil, lastModified: String? = nil,
                      timeout: TimeInterval = 30, session: URLSession = .shared) async throws -> FeedResponse {
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: timeout)
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("application/rss+xml, application/atom+xml, application/feed+json, application/xml;q=0.9, */*;q=0.8",
                         forHTTPHeaderField: "Accept")
        if let etag { request.setValue(etag, forHTTPHeaderField: "If-None-Match") }
        if let lastModified { request.setValue(lastModified, forHTTPHeaderField: "If-Modified-Since") }

        let (data, response) = try await loadBounded(request, maxBytes: maxFeedBytes, baseConfiguration: session.configuration)
        let http = response as? HTTPURLResponse
        let status = http?.statusCode ?? 200
        if status == 304 {
            return FeedResponse(feed: nil, finalURL: response.url ?? url,
                                etag: http?.value(forHTTPHeaderField: "ETag") ?? etag,
                                lastModified: http?.value(forHTTPHeaderField: "Last-Modified") ?? lastModified)
        }
        guard (200..<300).contains(status) else { throw FeedError.http(status) }
        let finalURL = response.url ?? url
        let feed = try FeedParser.parse(data, url: finalURL)
        return FeedResponse(feed: feed, finalURL: finalURL,
                            etag: http?.value(forHTTPHeaderField: "ETag"),
                            lastModified: http?.value(forHTTPHeaderField: "Last-Modified"))
    }

    /// Any page, for feed discovery. Returns the body and the address after redirects.
    static func fetchPage(_ url: URL, timeout: TimeInterval = 20) async throws -> (Data, URL) {
        var request = URLRequest(url: url, timeoutInterval: timeout)
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        let (data, response) = try await loadBounded(request, maxBytes: maxPageBytes, baseConfiguration: URLSessionConfiguration.default)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw FeedError.http(http.statusCode)
        }
        return (data, response.url ?? url)
    }

    private static func loadBounded(_ request: URLRequest, maxBytes: Int,
                                    baseConfiguration: URLSessionConfiguration) async throws -> (Data, URLResponse) {
        let loader = BoundedDataLoader(maxBytes: maxBytes)
        return try await loader.fetch(request, baseConfiguration: baseConfiguration)
    }
}

/// Streams a response via URLSessionDataDelegate and aborts immediately if it exceeds `maxBytes`.
private final class BoundedDataLoader: NSObject, URLSessionDataDelegate, @unchecked Sendable {
    private let maxBytes: Int
    private let lock = NSLock()
    private var buffer = Data()
    private var response: URLResponse?
    private var continuation: CheckedContinuation<(Data, URLResponse), Error>?
    private var session: URLSession?
    private var task: URLSessionDataTask?
    private var isCancelled = false

    init(maxBytes: Int) {
        self.maxBytes = maxBytes
    }

    func fetch(_ request: URLRequest, baseConfiguration: URLSessionConfiguration) async throws -> (Data, URLResponse) {
        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                lock.lock()
                if isCancelled {
                    lock.unlock()
                    continuation.resume(throwing: CancellationError())
                    return
                }
                let config = baseConfiguration.copy() as? URLSessionConfiguration ?? .ephemeral
                config.timeoutIntervalForRequest = request.timeoutInterval
                config.timeoutIntervalForResource = request.timeoutInterval
                let session = URLSession(configuration: config, delegate: self, delegateQueue: nil)
                let task = session.dataTask(with: request)
                self.continuation = continuation
                self.session = session
                self.task = task
                lock.unlock()
                task.resume()
            }
        } onCancel: {
            lock.lock()
            isCancelled = true
            let task = self.task
            let session = self.session
            lock.unlock()
            task?.cancel()
            session?.invalidateAndCancel()
        }
    }

    private func finish(_ result: Result<(Data, URLResponse), Error>) {
        lock.lock()
        let continuation = self.continuation
        self.continuation = nil
        let session = self.session
        self.session = nil
        self.task = nil
        lock.unlock()
        session?.invalidateAndCancel()
        guard let continuation else { return }
        switch result {
        case .success(let value): continuation.resume(returning: value)
        case .failure(let error): continuation.resume(throwing: error)
        }
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask,
                    didReceive response: URLResponse,
                    completionHandler: @escaping (URLSession.ResponseDisposition) -> Void) {
        if response.expectedContentLength > Int64(maxBytes) {
            completionHandler(.cancel)
            finish(.failure(FeedError.responseTooLarge))
            return
        }
        lock.lock()
        self.response = response
        lock.unlock()
        completionHandler(.allow)
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        lock.lock()
        let overflow = buffer.count + data.count > maxBytes
        if !overflow { buffer.append(data) }
        lock.unlock()
        if overflow {
            dataTask.cancel()
            finish(.failure(FeedError.responseTooLarge))
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        if let error {
            finish(.failure(error))
            return
        }
        lock.lock()
        let response = self.response
        let data = self.buffer
        lock.unlock()
        if let response {
            finish(.success((data, response)))
        } else {
            finish(.failure(FeedError.notAFeed))
        }
    }
}
