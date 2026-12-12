import Foundation

/// Only public catalog metadata. User data and cover downloads use separate clients.
actor CatalogClient {
    static let shared = CatalogClient()
    private let session: URLSession
    private let clock = ContinuousClock()
    private var nextStart = ContinuousClock.now
    private var cooldownUntil = ContinuousClock.now
    private var waiting: [(id: UUID, background: Bool)] = []
    private let contact: String?
    private var pending: [URL: Task<Data, Error>] = [:]
    private var readers: [URL: Set<UUID>] = [:]
    private let cache = NSCache<NSURL, Entry>()

    private final class Entry {
        let data: Data
        let expiry: ContinuousClock.Instant
        init(_ data: Data, expiry: ContinuousClock.Instant) {
            self.data = data
            self.expiry = expiry
        }
    }

    init(session: URLSession = .shared) {
        self.session = session
        let email = (Bundle.main.object(forInfoDictionaryKey: "OpenLibraryContact") as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        contact = email?.contains("@") == true ? email : nil
        cache.totalCostLimit = 12 * 1024 * 1024
        cache.countLimit = 80
    }

    func get<T: Decodable & Sendable>(_ type: T.Type, url: URL, background: Bool = false) async throws -> T {
        try Task.checkCancellation()
        let data: Data
        if let entry = cache.object(forKey: url as NSURL), entry.expiry > clock.now {
            data = entry.data
        } else {
            let token = UUID()
            let task = pending[url] ?? Task { try await download(url, background: background) }
            pending[url] = task
            readers[url, default: []].insert(token)
            defer { release(url, token) }
            data = try await withTaskCancellationHandler {
                try await task.value
            } onCancel: {
                Task { await self.release(url, token) }
            }
            try Task.checkCancellation()
            let value = try JSONDecoder().decode(type, from: data)
            let ttl: Duration = url.path == "/search.json" ? .seconds(900) : .seconds(3600)
            cache.setObject(Entry(data, expiry: clock.now + ttl), forKey: url as NSURL, cost: data.count)
            return value
        }
        return try JSONDecoder().decode(type, from: data)
    }

    private func release(_ url: URL, _ token: UUID) {
        guard readers[url]?.remove(token) != nil, readers[url]?.isEmpty == true else { return }
        readers[url] = nil
        pending.removeValue(forKey: url)?.cancel()
    }

    // Prioritize taps and typed searches over discovery and author suggestions.
    private func waitForSlot(background: Bool) async throws {
        let id = UUID()
        waiting.append((id, background))
        defer { waiting.removeAll { $0.id == id } }
        while true {
            try Task.checkCancellation()
            guard clock.now >= cooldownUntil else {
                throw NSError(domain: "openlibrary.org", code: 429)
            }
            let first = waiting.first { !$0.background } ?? waiting.first
            if first?.id == id, clock.now >= nextStart {
                nextStart = clock.now + .milliseconds(contact == nil ? 1000 : 350)
                return
            }
            try await clock.sleep(until: max(nextStart, clock.now + .milliseconds(20)))
        }
    }

    private func download(_ url: URL, background: Bool) async throws -> Data {
        let openLibrary = url.host == "openlibrary.org"
        var request = URLRequest(url: url, timeoutInterval: 15)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if openLibrary {
            request.setValue(contact.map { "Hilo/1.0 (\($0))" } ?? "Hilo/1.0", forHTTPHeaderField: "User-Agent")
            try await waitForSlot(background: background)
        }
        try Task.checkCancellation()
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
        if openLibrary && http.statusCode == 429 {
            let seconds = Int(http.value(forHTTPHeaderField: "Retry-After") ?? "") ?? 5
            cooldownUntil = max(cooldownUntil, clock.now + .seconds(min(86400, max(1, seconds))))
        }
        guard (200...299).contains(http.statusCode) else {
            throw NSError(domain: url.host ?? "Catalog", code: http.statusCode)
        }
        return data
    }
}
