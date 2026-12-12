"""Exercise the production catalog transport and pagination without external requests."""
from pathlib import Path
import subprocess
import tempfile

root = Path(__file__).resolve().parents[1]
source = r'''
import Foundation

final class Stub: URLProtocol, @unchecked Sendable {
    static let lock = NSLock()
    nonisolated(unsafe) static var hits: [String] = []
    static func snapshot() -> [String] { lock.withLock { hits } }
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}
    override func startLoading() {
        let url = request.url!
        let n = Self.lock.withLock {
            Self.hits.append(url.path)
            return Self.hits.filter { $0 == url.path }.count
        }
        let code = url.path == "/limited" ? 429 : 200
        let response = HTTPURLResponse(url: url, statusCode: code, httpVersion: nil,
                                        headerFields: ["Retry-After": "90"])!
        let json = url.path == "/retry" && n == 1 ? "broken" :
            #"{"numFound":1,"docs":[{"key":"/works/1","title":"A","subject":["Horror"]}]}"#
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(json.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }
}

@main struct Check {
    struct Row { let id = UUID() }
    @MainActor static func main() async throws {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [Stub.self]
        let client = CatalogClient(session: URLSession(configuration: config))
        let type = OpenLibrarySearchResponse.self
        let base = URL(string: "https://openlibrary.org/")!
        let start = ContinuousClock.now
        let url = base.appendingPathComponent("search.json")
        async let a = client.get(type, url: url)
        async let b = client.get(type, url: url)
        let pair = try await (a, b)
        assert(pair.0.docs.first?.subjects == ["Horror"] && pair.1.numFound == 1)
        _ = try await client.get(type, url: url)
        assert(Stub.snapshot() == ["/search.json"])

        let shared = base.appendingPathComponent("shared")
        let canceled = Task { try await client.get(type, url: shared) }
        let kept = Task { try await client.get(type, url: shared) }
        try await Task.sleep(for: .milliseconds(60))
        canceled.cancel()
        _ = try await kept.value
        do { _ = try await canceled.value; fatalError("published to canceled reader") }
        catch is CancellationError {}
        assert(Stub.snapshot() == ["/search.json", "/shared"])
        assert(start.duration(to: .now) >= .milliseconds(950))

        let retry = URL(string: "https://example.invalid/retry")!
        do { _ = try await client.get(type, url: retry); fatalError("invalid JSON accepted") }
        catch is DecodingError {}
        _ = try await client.get(type, url: retry)
        assert(Stub.snapshot().filter { $0 == "/retry" }.count == 2)
        for path in ["limited", "cooldown"] {
            do { _ = try await client.get(type, url: base.appendingPathComponent(path)); fatalError() }
            catch { assert((error as NSError).code == 429) }
        }
        assert(!Stub.snapshot().contains("/cooldown"))
        print("PASS: cache, shared readers, cancellation, spacing, malformed JSON retry, HTTP 429 and subjects")

        let rows = (0..<1204).map { _ in Row() }
        var calls = 0
        let result = try await collectionPages(identifiedBy: \Row.id) { range in
            calls += 1
            assert(range.count == 200)
            let offset = range.lowerBound == 0 ? 0 : range.lowerBound - 1
            return Array(rows.dropFirst(offset).prefix(200))
        }
        assert(calls == 7 && result.map(\.id) == rows.map(\.id))
        do {
            _ = try await collectionPages(identifiedBy: \Row.id) { range in
                if range.lowerBound > 0 { throw URLError(.notConnectedToInternet) }
                return Array(rows.prefix(200))
            }
            fatalError("partial result published")
        } catch let error as URLError { assert(error.code == .notConnectedToInternet) }
        print("PASS: 1204 items, boundary duplicate, failed page")
    }
}
'''
with tempfile.TemporaryDirectory(prefix='hilo-catalog-') as tmp:
    path = Path(tmp)
    (path / 'Checks.swift').write_text(source)
    subprocess.run(['xcrun', 'swiftc', '-parse-as-library', '-module-cache-path', str(path / 'cache'),
                    'Hilo/Services/CatalogClient.swift', 'Hilo/Helpers/CollectionPages.swift',
                    'Hilo/Models/OpenLibraryModels.swift', str(path / 'Checks.swift'),
                    '-o', str(path / 'checks')], cwd=root, check=True)
    subprocess.run([str(path / 'checks')], check=True, timeout=15)
