//
//  ProfileViewModel.swift
//  Hilo
//
//  Created by Cactu on 06-09-26.
//

import SwiftUI

@MainActor
@Observable
final class ProfileViewModel {



    // MARK: - Profile

    let avatar = ProfileAvatar()
    var coverImage: UIImage? { avatar.image }


    // MARK: - Basic stats

    var readCount: Int = 0
    var readingCount: Int = 0
    var toReadCount: Int = 0

    // MARK: - Activity

    var pagesRead: Int = 0
    var pagesRemaining: Int = 0
    var finishedThisYear: Int = 0
    var averageRating: Double = 0
    var reviewsCount: Int = 0
    var favoriteGenre: String = ""


    // MARK: - Currently Reading
    var currentlyReadingBooks: [CurrentlyReadingBook] = []

    /// Reuses the already loaded library snapshot so progress changes appear
    /// immediately when returning to ProfileView, without another network call.
    func syncFromLibrary(_ books: [UserLibraryBook]) {
        readCount = books.filter { $0.statusId == BookStatus.read.id }.count
        readingCount = books.filter { $0.statusId == BookStatus.reading.id }.count
        toReadCount = books.filter { $0.statusId == BookStatus.toRead.id }.count
        pagesRead = books.compactMap(\.currentPage).reduce(0, +)
        pagesRemaining = books.reduce(0) { total, book in
            guard let pages = book.edition.numberOfPages, pages > 0 else { return total }
            return total + max(pages - (book.currentPage ?? 0), 0)
        }
        let currentYear = Calendar.autoupdatingCurrent.component(.year, from: Date())
        finishedThisYear = books.filter { book in
            guard book.statusId == BookStatus.read.id,
                  let finishedAt = book.finishedAt,
                  let date = Self.parseDate(finishedAt) else { return false }
            return Calendar.autoupdatingCurrent.component(.year, from: date) == currentYear
        }.count

        currentlyReadingBooks = books
            .filter { $0.statusId == BookStatus.reading.id }
            .map { book in
                CurrentlyReadingBook(
                    userBookId: book.userBookId,
                    currentPage: book.currentPage ?? 0,
                    book: CurrentBook(
                        title: book.book.title,
                        authors: book.book.bookAuthors.map {
                            CurrentBookAuthor(name: $0.author.name)
                        }
                    ),
                    edition: CurrentBookEdition(
                        numberOfPages: book.edition.numberOfPages,
                        coverURL: book.edition.coverUrl
                    )
                )
            }
    }

    private static let fractionalTimestamp: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()

    private static let timestamp = ISO8601DateFormatter()

    private static func parseDate(_ value: String) -> Date? {
        if value.count == 10 { return ReadingDay.parse(value) }
        return fractionalTimestamp.date(from: value) ?? timestamp.date(from: value)
    }
}
