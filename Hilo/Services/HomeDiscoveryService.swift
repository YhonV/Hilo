import Foundation
import Supabase

@MainActor
final class HomeDiscoveryService {
    static let shared = HomeDiscoveryService()
    private var cached: [UUID: DiscoveryLibraryEntry] = [:]

    private struct Genre: Decodable { let name: String }
    private struct GenreLink: Decodable { let genres: Genre? }
    private struct Record: Decodable {
        let id: UUID
        let books: Metadata?
        var open_library_work_id: String? { books?.open_library_work_id }
        var book_genres: [GenreLink]? { books?.book_genres }
    }
    private struct Metadata: Decodable {
        let open_library_work_id: String?
        let book_genres: [GenreLink]?
    }

    func libraryEntries(books: [UserLibraryBook], force: Bool = false) async throws -> [DiscoveryLibraryEntry] {
        DiscoveryDiagnostics.log("Library input: \(books.count) entries; cached: \(cached.count); force: \(force)")
        guard !books.isEmpty else { return [] }
        let ids = Set(books.map(\.bookId))
        cached = cached.filter { ids.contains($0.key) }
        var missing = Array(ids.filter { cached[$0] == nil })
        if force {
            // Retry a bounded sample without refetching the entire library.
            missing += ids.filter { cached[$0]?.genres.isEmpty == true }.shuffled().prefix(2)
        }
        if !missing.isEmpty {
            var records: [Record] = []
            for start in stride(from: 0, to: missing.count, by: 50) {
                try Task.checkCancellation()
                let ids = missing[start..<min(start + 50, missing.count)]
                let batch: [Record]
                do {
                    DiscoveryDiagnostics.log("Query books + book_genres + genres for IDs: \(ids.map(\.uuidString).sorted())")
                    let response = try await supabase.from("user_book")
                        .select("id:book_id, books(open_library_work_id, book_genres(genres(name)))")
                        .eq("user_id", value: books[0].userId)
                        .is("deleted_at", value: nil)
                        .in("book_id", values: ids.map(\.uuidString)).execute()
                    DiscoveryDiagnostics.log("Supabase response (IDs and genres only): \(String(data: response.data, encoding: .utf8) ?? "<invalid UTF-8>")")
                    batch = try JSONDecoder().decode([Record].self, from: response.data)
                } catch {
                    DiscoveryDiagnostics.log("Genre query/decoding failed: \(String(reflecting: error))")
                    try Task.checkCancellation()
                    // Older schemas may not expose the genre relation. Work IDs are
                    // already used by LibraryService and let us recover catalog topics.
                    batch = try await supabase.from("user_book")
                        .select("id:book_id, books(open_library_work_id)")
                        .eq("user_id", value: books[0].userId)
                        .is("deleted_at", value: nil)
                        .in("book_id", values: ids.map(\.uuidString)).execute().value
                }
                records.append(contentsOf: batch)
            }
            DiscoveryDiagnostics.log("Supabase returned \(records.count) of \(missing.count) requested books. Empty arrays can indicate RLS visibility.")
            let byID = Dictionary(books.map { ($0.bookId, $0) }, uniquingKeysWith: { first, _ in first })
            var remainingLookups = 2
            for record in records {
                try Task.checkCancellation()
                guard let book = byID[record.id] else { continue }
                let names = record.book_genres?.compactMap { $0.genres?.name } ?? []
                var genres = Set(names.compactMap(BookGenre.init(rawValue:)))
                genres.formUnion(OpenLibraryService.shared.extractGenres(from: names))
                DiscoveryDiagnostics.log("Book \(record.id): raw genres=\(names); recognized=\(genres.map(\.rawValue).sorted())")
                if genres.isEmpty, remainingLookups > 0, let workID = record.open_library_work_id {
                    remainingLookups -= 1
                    do {
                        DiscoveryDiagnostics.log("No recognized genres; loading Open Library work \(workID)")
                        let work = try await OpenLibraryService.shared.getWorkDetails(workId: workID, background: true)
                        genres.formUnion(OpenLibraryService.shared.extractGenres(from: work.subjects ?? []))
                        DiscoveryDiagnostics.log("Work topics: \(work.subjects?.count ?? 0); mapped genres=\(genres.map(\.rawValue).sorted())")
                    } catch {
                        DiscoveryDiagnostics.log("Work fallback failed: \(String(reflecting: error))")
                        try Task.checkCancellation()
                    }
                }
                cached[record.id] = DiscoveryLibraryEntry(workID: record.open_library_work_id,
                    title: book.book.title, genres: Array(genres))
            }
        }
        return Dictionary(grouping: books, by: \.bookId).values.compactMap { entries in
            guard let book = entries.first else { return nil }
            return cached[book.bookId] ?? DiscoveryLibraryEntry(workID: nil, title: book.book.title, genres: [])
        }
    }
}
