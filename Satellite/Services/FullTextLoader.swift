import Foundation
import WebKit

/// Pulls the article text out of a web page with Mozilla's Readability (ReadabilityScript.swift),
/// the same code behind Firefox's Reader View. Runs entirely on the phone: the page's HTML is
/// downloaded, loaded into an off-screen web view with its own scripts, images and styles blocked,
/// and Readability runs over the result.
@MainActor
final class FullTextLoader: NSObject {
    static let shared = FullTextLoader()

    private var rulesTask: Task<WKContentRuleList?, Never>?
    /// Cap downloaded HTML at 5 MB so links to PDFs/audio/binaries can't blow up memory.
    private static let maxBytes = 5 * 1024 * 1024

    /// A Safari user agent; some sites send a stripped page to unknown clients.
    private static let browserAgent = "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1"

    func load(_ url: URL) async -> String? {
        guard url.isHTTP else { return nil }
        do {
            var request = URLRequest(url: url, timeoutInterval: 20)
            request.setValue(Self.browserAgent, forHTTPHeaderField: "User-Agent")
            request.setValue("text/html,application/xhtml+xml;q=0.9,*/*;q=0.1", forHTTPHeaderField: "Accept")
            guard let (data, response) = try await fetchHTML(request) else { return nil }
            let html = Self.decodeHTML(data, encodingName: response.textEncodingName)
            let content = try await extract(html: html, base: response.url ?? url, script: ReadabilityScript.source)
            return content.isEmpty ? nil : content
        } catch {
            return nil
        }
    }

    private func fetchHTML(_ request: URLRequest) async throws -> (Data, URLResponse)? {
        let loader = BoundedHTMLLoader(maxBytes: Self.maxBytes)
        return try await loader.fetch(request)
    }

    private static func decodeHTML(_ data: Data, encodingName: String?) -> String {
        if let name = encodingName {
            let cfEncoding = CFStringConvertIANACharSetNameToEncoding(name as CFString)
            if cfEncoding != kCFStringEncodingInvalidId {
                let nsEncoding = CFStringConvertEncodingToNSStringEncoding(cfEncoding)
                if let decoded = String(data: data, encoding: String.Encoding(rawValue: nsEncoding)) {
                    return decoded
                }
            }
        }
        return String(data: data, encoding: .utf8)
            ?? String(data: data, encoding: .windowsCP1252)
            ?? String(data: data, encoding: .isoLatin1)
            ?? String(decoding: data, as: UTF8.self)
    }

    private func extract(html: String, base: URL, script: String) async throws -> String {
        let config = WKWebViewConfiguration()
        config.defaultWebpagePreferences.allowsContentJavaScript = false
        if let rules = await rules() { config.userContentController.add(rules) }
        let webView = WKWebView(frame: CGRect(x: 0, y: 0, width: 390, height: 844), configuration: config)
        let waiter = LoadWaiter()
        webView.navigationDelegate = waiter
        defer {
            webView.stopLoading()
            webView.navigationDelegate = nil
        }
        webView.loadHTMLString(html, baseURL: base)
        try await waiter.wait(seconds: 15)
        // Runs in the app's own script world, which works with the page's scripts turned off.
        let js = script + """

        ;(function () {
            var article = new Readability(document.cloneNode(true)).parse();
            return article && article.content ? article.content : "";
        })();
        """
        let result = try await webView.evaluateJavaScript(js, in: nil, contentWorld: .defaultClient)
        return result as? String ?? ""
    }

    /// Blocks everything but the HTML itself while extracting: Readability only needs the DOM.
    /// Cached as a Task so concurrent extractions await the same compilation instead of bypassing rules.
    private func rules() async -> WKContentRuleList? {
        if let rulesTask { return await rulesTask.value }
        let task = Task<WKContentRuleList?, Never> { @MainActor in
            let json = """
            [{"trigger": {"url-filter": ".*", "resource-type": ["image", "style-sheet", "script", "font", "media", "raw", "svg-document", "popup"]},
              "action": {"type": "block"}}]
            """
            return try? await WKContentRuleListStore.default()
                .compileContentRuleList(forIdentifier: "satellite.fulltext", encodedContentRuleList: json)
        }
        rulesTask = task
        return await task.value
    }
}

/// Downloads an HTML response with Content-Type validation and a hard byte cap, aborting early on
/// non-HTML or oversized responses before they enter memory.
private final class BoundedHTMLLoader: NSObject, URLSessionDataDelegate, @unchecked Sendable {
    private let maxBytes: Int
    private let lock = NSLock()
    private var buffer = Data()
    private var response: URLResponse?
    private var continuation: CheckedContinuation<(Data, URLResponse)?, Error>?
    private var session: URLSession?

    init(maxBytes: Int) {
        self.maxBytes = maxBytes
    }

    func fetch(_ request: URLRequest) async throws -> (Data, URLResponse)? {
        try await withCheckedThrowingContinuation { continuation in
            let config = URLSessionConfiguration.ephemeral
            config.timeoutIntervalForRequest = request.timeoutInterval
            config.timeoutIntervalForResource = request.timeoutInterval
            let session = URLSession(configuration: config, delegate: self, delegateQueue: nil)
            lock.lock()
            self.continuation = continuation
            self.session = session
            lock.unlock()
            session.dataTask(with: request).resume()
        }
    }

    private func finish(_ result: Result<(Data, URLResponse)?, Error>) {
        lock.lock()
        let continuation = self.continuation
        self.continuation = nil
        let session = self.session
        self.session = nil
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
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            completionHandler(.cancel)
            finish(.success(nil))
            return
        }
        if let mime = response.mimeType?.lowercased(),
           mime != "text/html" && mime != "application/xhtml+xml" {
            completionHandler(.cancel)
            finish(.success(nil))
            return
        }
        if response.expectedContentLength > Int64(maxBytes) {
            completionHandler(.cancel)
            finish(.success(nil))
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
            finish(.success(nil))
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
            finish(.success(nil))
        }
    }
}

/// Waits for a web view to finish loading, with a time limit.
@MainActor
private final class LoadWaiter: NSObject, WKNavigationDelegate {
    private var continuation: CheckedContinuation<Void, Error>?
    private var timeoutTask: Task<Void, Never>?

    func wait(seconds: Double) async throws {
        try await withCheckedThrowingContinuation { continuation in
            self.continuation = continuation
            timeoutTask = Task { @MainActor [weak self] in
                try? await Task.sleep(for: .seconds(seconds))
                self?.finish(URLError(.timedOut))
            }
        }
    }

    private func finish(_ error: Error?) {
        timeoutTask?.cancel()
        timeoutTask = nil
        guard let continuation else { return }
        self.continuation = nil
        if let error { continuation.resume(throwing: error) } else { continuation.resume() }
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) { finish(nil) }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) { finish(error) }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) { finish(error) }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) { finish(URLError(.cannotLoadFromNetwork)) }
}
