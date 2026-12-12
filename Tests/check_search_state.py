"""Offline retry, cached search recovery, and out-of-order search completion."""
from pathlib import Path
import subprocess
import tempfile
root = Path(__file__).resolve().parents[1]
source = """
import SwiftUI
struct Book: Sendable {
    let externalId: String
    let title: String
    var authors: [String] = []
    var cover = ""
}
@MainActor final class OpenLibraryService {
    static let shared = OpenLibraryService()
    var pending: [String: CheckedContinuation<[Book], Error>] = [:]
    func searchBooks(query: String, offset: Int = 0, background: Bool = false) async throws -> [Book] {
        try await withCheckedThrowingContinuation { pending[query] = $0 }
    }
}
"""
source += (root / 'Hilo/Services/SearchHistoryService.swift').read_text()
source += (root / 'Hilo/Features/Search/ViewModels/SearchViewModel.swift').read_text()
source += """
@main struct Checks {
    @MainActor static func main() async {
        let history = SearchHistoryService.shared
        let userA = UUID(), userB = UUID()
        history.setUser(userA)
        defer {
            for user in [userA, userB] {
                UserDefaults.standard.removeObject(forKey: "recent_book_searches." + user.uuidString)
            }
        }
        let vm = SearchViewModel()
        let service = OpenLibraryService.shared
        func begin(_ query: String) async -> Task<Void, Never> {
            vm.searchText = query
            let task = Task { await vm.searchBooks() }
            while service.pending[query] == nil { await Task.yield() }
            return task
        }
        let first = await begin("Alpha")
        service.pending.removeValue(forKey: "Alpha")!.resume(returning: [Book(externalId: "a", title: "Alpha")])
        await first.value
        let failure = await begin("Beta")
        service.pending.removeValue(forKey: "Beta")!.resume(throwing: URLError(.notConnectedToInternet))
        await failure.value
        assert(vm.searchError != nil && !vm.isSearching)
        vm.searchText = "Alpha"
        await vm.searchBooks()
        assert(vm.books.first?.externalId == "a" && vm.searchError == nil)
        let old = await begin("Older")
        let latest = await begin("Latest")
        service.pending.removeValue(forKey: "Older")!.resume(throwing: URLError(.notConnectedToInternet))
        await old.value
        assert(vm.isSearching && vm.searchError == nil)
        service.pending.removeValue(forKey: "Latest")!.resume(returning: [])
        await latest.value
        assert(vm.hasSearched && !vm.isSearching && vm.searchError == nil)
        let page = await begin("Pages")
        let results = (0..<20).map { Book(externalId: String($0), title: "Title") }
        service.pending.removeValue(forKey: "Pages")!.resume(returning: results)
        await page.value
        assert(vm.hasMore)
        let more = Task { await vm.loadMore() }
        while service.pending["Pages"] == nil { await Task.yield() }
        service.pending.removeValue(forKey: "Pages")!.resume(returning: [results[0], Book(externalId: "new", title: "Next")])
        await more.value
        assert(vm.books.count == 21 && !vm.hasMore)
        vm.searchText = "PÁGES"
        await vm.searchBooks()
        assert(vm.books.count == 20 && vm.hasMore)
        vm.restoreInitialBooks()
        assert(!vm.isSearching && !vm.recommendationsIsLoading && !vm.hasSearched)
        let pending = await begin("Previous account")
        history.setUser(userB)
        service.pending.removeValue(forKey: "Previous account")!.resume(returning: [])
        await pending.value
        assert(history.getRecentSearches().isEmpty && !vm.hasSearched)
        history.setUser(userA)
        assert(history.getRecentSearches().count == 3)
        print("PASS: isolated history, pagination, cache, stale account responses")
        print("PASS: offline feedback, cached query recovery, stale errors and loading reset")
    }
}
"""
with tempfile.TemporaryDirectory(prefix='hilo-search-') as tmp:
    path = Path(tmp)
    (path/'Checks.swift').write_text(source)
    subprocess.run(['xcrun', 'swiftc', '-parse-as-library', '-module-cache-path', str(path/'cache'),
                    str(path/'Checks.swift'), '-o', str(path/'checks')], check=True)
    subprocess.run([str(path/'checks')], check=True, timeout=20)
