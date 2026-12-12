"""Exercise concurrent book quote loads against the actual view model."""
from pathlib import Path
import subprocess
import tempfile

root = Path(__file__).resolve().parents[1]
source = (root / 'Hilo/Models/Quote.swift').read_text()
source += """
struct UserLibraryBook {
    let userBookId: UUID
    let book: BookInfo
    let edition: EditionInfo
}
struct BookInfo { let title: String }
struct EditionInfo { let coverUrl: String?; let numberOfPages: Int? }
@MainActor final class QuoteService {
    static var pending: [UUID: CheckedContinuation<[Quote], Error>] = [:]
    func getQuotes(userBookId: UUID) async throws -> [Quote] {
        try await withCheckedThrowingContinuation { Self.pending[userBookId] = $0 }
    }
    func saveQuote(request: CreateQuoteParams) async throws -> Quote { fatalError("unused") }
    func deleteQuote(quoteId: UUID) async throws {}
    func updateQuote(quoteId: UUID, request: UpdateQuoteParams) async throws -> Quote { fatalError("unused") }
    func updateQuoteTemplate(quoteId: UUID, templateId: Int) async throws -> Quote { fatalError("unused") }
    func getAllQuotes(userId: UUID) async throws -> [Quote] { [] }
}
"""
source += (root / 'Hilo/Helpers/SharedLoad.swift').read_text()
source += (root / 'Hilo/Features/Library/ViewModels/QuoteViewModel.swift').read_text()
source += r"""
@main struct Checks {
    @MainActor static func main() async throws {
        let vm = QuoteViewModel()
        let a = UUID(), b = UUID()
        func quote(_ book: UUID) -> Quote {
            Quote(id: UUID(), userBookId: book, content: "Text",
                  pageNumber: nil, sourceType: .manual, createdAt: "", updatedAt: "")
        }
        let qa = quote(a), qb = quote(b)
        let first = Task { try await vm.getQuotes(userBookId: a) }
        while QuoteService.pending[a] == nil { await Task.yield() }
        let second = Task { try await vm.getQuotes(userBookId: b) }
        while QuoteService.pending[b] == nil { await Task.yield() }
        QuoteService.pending.removeValue(forKey: b)!.resume(returning: [qb])
        try await second.value
        QuoteService.pending.removeValue(forKey: a)!.resume(returning: [qa])
        try await first.value
        assert(vm.quotes.filter { $0.userBookId == a }.map(\.id) == [qa.id])
        assert(vm.quotes.filter { $0.userBookId == b }.map(\.id) == [qb.id])
        let retry = Task { try await vm.getQuotes(userBookId: a) }
        while QuoteService.pending[a] == nil { await Task.yield() }
        QuoteService.pending.removeValue(forKey: a)!.resume(returning: [qa])
        try await retry.value
        assert(vm.quotes.count == 2, "Reload must not duplicate quotes")
        try await vm.deleteQuote(quoteId: qa.id)
        assert(vm.quotes.map(\.id) == [qb.id])
        print("PASS: out-of-order book loads, reload without duplicates, deletion isolation")
    }
}
"""
with tempfile.TemporaryDirectory(prefix='hilo-quote-isolation-') as tmp:
    path = Path(tmp)
    (path / 'Checks.swift').write_text(source)
    subprocess.run(['xcrun', 'swiftc', '-parse-as-library', '-module-cache-path', str(path/'cache'),
                    str(path/'Checks.swift'), '-o', str(path/'checks')], check=True)
    subprocess.run([str(path/'checks')], check=True)
