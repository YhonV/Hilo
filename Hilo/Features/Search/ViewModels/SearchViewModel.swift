//
//  SearchViewModel.swift
//  Hilo
//
//  Created by Cactu on 09-08-26.
//
import SwiftUI

@MainActor
@Observable
class SearchViewModel {
    var books: [Book] = []
    var isSearching = false
    var searchError: String?
    private var searchRequestID = UUID()
    var searchText: String = ""
    private var lastSearchQuery: String?
    private var searchCache: [String: (books: [Book], date: Date)] = [:]
    private var nextOffset = 0
    private(set) var hasMore = false
    private(set) var loadingMore = false
    private(set) var moreFailed = false
    private var recommendationsTask: Task<Void, Never>?
    var recommendedBooks: [Book] = []
    var recommendationsIsLoading = false
    var hasSearched = false
    var recentSearches: [String] = []
    var discoveryBooks: [Book] = []
    var discoveryIsLoading = false
    
    // MARK: - Función de buscar libros
    func searchBooks() async {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard query.count >= 2 else { return }
        let key = normalized(query)
        let owner = SearchHistoryService.shared.activeUserID
        if query == lastSearchQuery, let cached = searchCache[key],
           Date().timeIntervalSince(cached.date) < 900 { return }
        lastSearchQuery = nil
        loadingMore = false
        moreFailed = false
        hasMore = false
        let requestID = UUID()
        searchRequestID = requestID
        isSearching = true
        searchError = nil
        recommendationsIsLoading = false
        defer {
            if searchRequestID == requestID { isSearching = false }
        }
        recommendationsTask?.cancel()
        hasSearched = false
        books = []
        recommendedBooks = []
        do {
            let fetchedBooks: [Book]
            if let cached = searchCache[key], Date().timeIntervalSince(cached.date) < 900 {
                fetchedBooks = cached.books
            } else {
                fetchedBooks = try await OpenLibraryService.shared.searchBooks(query: query)
            }

            let sortedBooks = fetchedBooks.sorted { firstBook, secondBook in

                let firstScore = titleMatchScore(title: firstBook.title, query: query)

                let secondScore = titleMatchScore(title: secondBook.title, query: query)

                return firstScore > secondScore
            }

            try Task.checkCancellation()
            guard owner == SearchHistoryService.shared.activeUserID, searchRequestID == requestID,
                  searchText.trimmingCharacters(in: .whitespacesAndNewlines) == query else { return }

            var seen = Set<String>()
            books = sortedBooks.filter { seen.insert($0.externalId).inserted }
            nextOffset = fetchedBooks.count
            hasMore = fetchedBooks.count == 20
            if searchCache[key] == nil, searchCache.count >= 20,
               let oldest = searchCache.min(by: { $0.value.date < $1.value.date })?.key {
                searchCache[oldest] = nil
            }
            if searchCache[key].map({ Date().timeIntervalSince($0.date) >= 900 }) ?? true {
                searchCache[key] = (sortedBooks, Date())
            }
            lastSearchQuery = query
            hasSearched = true
            SearchHistoryService.shared.saveSearch(query)
            loadRecentSearches()
            
            recommendationsTask = Task {
                await getRecommendedBooks()
            }

        } catch is CancellationError {
            return

        } catch {
            guard !Task.isCancelled, owner == SearchHistoryService.shared.activeUserID, searchRequestID == requestID,
                  searchText.trimmingCharacters(in: .whitespacesAndNewlines) == query else { return }
            searchError = String(localized: "search_load_error")
        }
    }
    
    func restoreInitialBooks() {
        searchRequestID = UUID()
        isSearching = false
        searchError = nil
        recommendationsIsLoading = false
        recommendationsTask?.cancel()
        books = []
        loadingMore = false
        moreFailed = false
        hasMore = false
        recommendedBooks = []
        hasSearched = false
        lastSearchQuery = nil
    }
    
    private func normalized(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
            .split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    func loadMore() async {
        guard let query = lastSearchQuery, hasMore, !loadingMore,
              query == searchText.trimmingCharacters(in: .whitespacesAndNewlines) else { return }
        let id = searchRequestID
        loadingMore = true
        moreFailed = false
        defer { if id == searchRequestID { loadingMore = false } }
        do {
            let page = try await OpenLibraryService.shared.searchBooks(query: query, offset: nextOffset)
            guard !Task.isCancelled, id == searchRequestID,
                  query == searchText.trimmingCharacters(in: .whitespacesAndNewlines) else { return }
            var seen = Set(books.map(\.externalId))
            books.append(contentsOf: page.filter { seen.insert($0.externalId).inserted })
            recommendedBooks.removeAll { seen.contains($0.externalId) }
            nextOffset += page.count
            hasMore = page.count == 20
        } catch {
            if id == searchRequestID && !Task.isCancelled { moreFailed = true }
        }
    }

    private func titleMatchScore(title: String, query: String) -> Int {

        let normalizedTitle = normalized(title)
        let normalizedQuery = normalized(query)

        if normalizedTitle == normalizedQuery {
            return 100
        }

        if normalizedTitle.hasPrefix(normalizedQuery) {
            return 80
        }

        if normalizedTitle.contains(normalizedQuery) {
            return 60
        }

        return 0
    }
    
    // MARK: - Recomendación de libros
    private func getRecommendedBooks() async {
        guard !Task.isCancelled else { return }
        let id = searchRequestID
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let mainBook = books.first,
              let author = mainBook.authors.first,
              !author.isEmpty else {
            recommendedBooks = []
            return
        }
        
        recommendationsIsLoading = true
        defer {
            if id == searchRequestID {
                recommendationsIsLoading = false
            }
        }

        do {
            let fetchedBooks = try await OpenLibraryService.shared.searchBooks(
                query: "author:\"\(author)\"", background: true
            )

            try Task.checkCancellation()

            guard searchText.trimmingCharacters(in: .whitespacesAndNewlines) == query else { return }
            let existingIds = Set(books.map(\.externalId))

            recommendedBooks = Array(
                fetchedBooks.filter { book in
                    !existingIds.contains(book.externalId)
                    && book.authors.contains {
                        $0.compare(author, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
                    }
                }
                .prefix(8)
            )

        } catch is CancellationError {
            return
        } catch let error as URLError where error.code == .cancelled {
            return
        } catch {
            guard !Task.isCancelled,
                  searchText.trimmingCharacters(in: .whitespacesAndNewlines) == query else { return }
            recommendedBooks = []
            print("Error cargando recomendaciones: \(error)")
        }
    }
    
    // MARK: - Obtener búsquedas recientes
    func loadRecentSearches() {
        recentSearches = SearchHistoryService.shared.getRecentSearches()
    }
    
    // MARK: - Eliminar historial de búsquedas
    func clearRecentSearches() {
        SearchHistoryService.shared.clearHistory()
        recentSearches = []
    }
    
    
    // MARK: - Descubrir libros
    
    func loadDiscoveryBooks(forceRefresh: Bool = false) async {
        guard !discoveryIsLoading else { return }
        guard forceRefresh || discoveryBooks.isEmpty else { return }


        discoveryIsLoading = true
        defer { discoveryIsLoading = false }

        let queries = [
            "subject:fantasy",
            "subject:science_fiction",
            "subject:mystery",
            "subject:romance",
            "subject:horror",
            "subject:adventure",
            "subject:thriller",
            "subject:historical_fiction",
            "subject:dystopian_fiction",
            "subject:young_adult_fiction"
        ]

        let selectedQueries = Array(queries.shuffled().prefix(4))

        do {
            let results = await withTaskGroup(of: [Book].self) { group in

                for query in selectedQueries {
                    group.addTask {
                        do {
                            return try await OpenLibraryService.shared.searchBooks(
                                query: query,
                                offset: Int.random(in: 0...5) * 20, background: true
                            )
                        } catch {
                            return []
                        }
                    }
                }

                var allResults: [[Book]] = []

                for await books in group {
                    allResults.append(books)
                }

                return allResults
            }

            try Task.checkCancellation()

            var discoveredBooks: [Book] = []
            var existingIds = Set<String>()

            for books in results {
                let candidates = books.filter {
                    !$0.cover.isEmpty &&
                    !existingIds.contains($0.externalId)
                }

                for book in candidates.prefix(2) {
                    discoveredBooks.append(book)
                    existingIds.insert(book.externalId)
                }
            }

            if !discoveredBooks.isEmpty { discoveryBooks = discoveredBooks }

        } catch is CancellationError {
            return
        } catch {
            print("Error cargando libros para descubrir:", error)
        }
    }


}
