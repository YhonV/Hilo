"""Regression checks against LibraryViewModel with a service double."""
from pathlib import Path
import subprocess
import tempfile
root = Path(__file__).resolve().parents[1]
source = '''import SwiftUI
struct LibraryStatus { let name: String }
struct UserLibraryBook {
    let userBookId: UUID
    var statusId = 1
    var status = LibraryStatus(name: "reading")
    var currentPage: Int? = 0
    var startedAt: String? = nil
    var finishedAt: String? = nil
}
@MainActor final class LibraryService {
    static var fails = false
    static var rows: [UserLibraryBook] = []
    static var requests = 0
    static var paused = false
    static var pending: CheckedContinuation<Void, Never>?
    func getUsersBook(userId: UUID) async throws -> [UserLibraryBook] {
        Self.requests += 1
        let rows = Self.rows
        if Self.paused { await withCheckedContinuation { Self.pending = $0 } }
        return rows
    }
    func updateBookProgress(userBookId: UUID, currentPage: Int) async throws {
        if Self.fails { throw URLError(.notConnectedToInternet) }
    }
    func restartReading(userBookId: UUID) async throws -> UserLibraryBook {
        try await updateBookProgress(userBookId: userBookId, currentPage: 0)
        return UserLibraryBook(userBookId: userBookId)
    }
    func finishReading(userBookId: UUID) async throws -> UserLibraryBook {
        try await updateBookProgress(userBookId: userBookId, currentPage: 100)
        return UserLibraryBook(userBookId: userBookId, statusId: 2, currentPage: 100)
    }
    func getUserBook(userBookId: UUID) async throws -> UserLibraryBook { UserLibraryBook(userBookId: userBookId) }
    func removeBookFromLibrary(userBookId: UUID) async throws {}
}
'''
source += (root / 'Hilo/Helpers/SharedLoad.swift').read_text()
source += (root / 'Hilo/Features/Library/ViewModels/LibraryViewModel.swift').read_text()
source += '''
@main struct Checks {
    @MainActor static func main() async throws {
        let a = UserLibraryBook(userBookId: UUID())
        let b = UserLibraryBook(userBookId: UUID())
        let c = UserLibraryBook(userBookId: UUID())
        let vm = LibraryViewModel()
        vm.userBooks = [a, b, c]
        try await vm.updateBookProgres(userBookId: c.userBookId, currentPage: 50)
        assert(vm.userBooks.map(\\.userBookId) == [c.userBookId, a.userBookId, b.userBookId])
        assert(vm.userBooks.first?.currentPage == 50)
        try await vm.restartReading(userBookId: b.userBookId)
        assert(vm.userBooks.first?.userBookId == b.userBookId)
        try await vm.finishReading(userBookId: a.userBookId)
        assert(vm.userBooks.first?.userBookId == a.userBookId)
        assert(vm.userBooks.first?.status.name == "read")
        let order = vm.userBooks.map(\\.userBookId)
        let lastAction = vm.lastReadingAction
        assert(lastAction != nil)
        LibraryService.fails = true
        do { try await vm.updateBookProgres(userBookId: c.userBookId, currentPage: 80); assertionFailure() } catch {}
        assert(vm.userBooks.map(\\.userBookId) == order)
        assert(vm.userBooks.last?.currentPage == 50)
        assert(vm.lastReadingAction == lastAction)
        LibraryService.fails = false
        try await vm.updateBookProgres(userBookId: a.userBookId, currentPage: 100)
        assert(vm.lastReadingAction == lastAction)
        try await vm.updateBookProgres(userBookId: a.userBookId, currentPage: 90)
        assert(vm.lastReadingAction == lastAction)
        LibraryService.rows = vm.userBooks
        try await vm.getUserBooks(userId: UUID())
        assert(vm.userBooks.map(\\.userBookId) == order)
        let id = UUID()
        LibraryService.paused = true
        let first = Task { try await vm.getUserBooks(userId: id) }
        while LibraryService.pending == nil { await Task.yield() }
        let second = Task { try await vm.getUserBooks(userId: id) }
        for _ in 0..<10 { await Task.yield() }
        assert(LibraryService.requests == 2) // one initial load plus one shared load
        try await vm.updateBookProgres(userBookId: a.userBookId, currentPage: 95)
        LibraryService.rows = vm.userBooks
        LibraryService.paused = false
        LibraryService.pending?.resume()
        try await first.value
        try await second.value
        assert(vm.userBooks.first?.currentPage == 95)
        assert(LibraryService.requests == 3)
        try await vm.getUserBooks(userId: id)
        assert(LibraryService.requests == 3)
        print("PASS: shared read, stale response discarded after write, cache reused")
        print("PASS: progress/restart/finish move to front, preserve remaining order, failed writes do not reorder")
    }
}
'''
with tempfile.TemporaryDirectory(prefix='hilo-recency-') as tmp:
    path = Path(tmp)
    (path/'Checks.swift').write_text(source)
    subprocess.run(['xcrun','swiftc','-parse-as-library','-module-cache-path',str(path/'cache'),str(path/'Checks.swift'),'-o',str(path/'checks')],check=True)
    subprocess.run([str(path/'checks')],check=True)
