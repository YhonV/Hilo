//
//  SearchHistoryService.swift
//  Hilo
//
//  Created by Cactu on 12-10-26.
//

import Foundation

@MainActor
final class SearchHistoryService {

    static let shared = SearchHistoryService()

    private(set) var activeUserID: UUID?
    private var storageKey: String? { activeUserID.map { "recent_book_searches." + $0.uuidString } }

    func setUser(_ id: UUID?) {
        // The legacy shared list has no trustworthy owner.
        activeUserID = id
    }
    private let maxSearches = 3

    private init() {}

    func getRecentSearches() -> [String] {
        guard let storageKey else { return [] }
        return UserDefaults.standard.stringArray(forKey: storageKey) ?? []
    }

    func saveSearch(_ query: String) {
        let cleanQuery = query.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        guard let storageKey, !cleanQuery.isEmpty else { return }

        var searches = getRecentSearches()

        searches.removeAll {
            $0.compare(
                cleanQuery,
                options: [.caseInsensitive, .diacriticInsensitive]
            ) == .orderedSame
        }

        searches.insert(cleanQuery, at: 0)

        UserDefaults.standard.set(
            Array(searches.prefix(maxSearches)),
            forKey: storageKey
        )
    }

    func clearHistory() {
        guard let storageKey else { return }
        UserDefaults.standard.removeObject(forKey: storageKey)
        UserDefaults.standard.removeObject(forKey: "recent_book_searches")
    }
}

