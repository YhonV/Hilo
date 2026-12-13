import Foundation

enum LibraryLayout {
    case grid, list, carousel
}

enum LibraryOrder {
    case recent, title, author

    func books(in library: [UserLibraryBook], status: BookStatus?) -> [UserLibraryBook] {
        let books = status.map { status in library.filter { $0.statusId == status.id } } ?? library
        // The library is already in activity order. Preserve it for equal sort keys.
        switch self {
        case .recent:
            return books
        case .title:
            return books.sorted { $0.book.title.localizedStandardCompare($1.book.title) == .orderedAscending }
        case .author:
            return books.map { (book: $0, key: $0.authorLine) }
                .sorted { $0.key.localizedStandardCompare($1.key) == .orderedAscending }
                .map(\.book)
        }
    }
}

extension UserLibraryBook {
    var authorLine: String {
        let names = book.bookAuthors.map(\.author.name).filter { !$0.isEmpty }
        return names.isEmpty ? String(localized: "book_unknown_author") : names.joined(separator: ", ")
    }

    var libraryStatusText: String {
        if statusId == BookStatus.read.id { return String(localized: "read") }
        if statusId == BookStatus.toRead.id { return String(localized: "to_read") }
        if let readingFraction {
            return String(format: String(localized: "reading_progress_percentage"), Int((readingFraction * 100).rounded()))
        }
        if let currentPage, currentPage > 0 {
            return String(format: String(localized: "reading_page_number"), currentPage)
        }
        return String(localized: "reading")
    }

    var readingFraction: Double? {
        guard statusId == BookStatus.reading.id,
              let total = edition.numberOfPages, total > 0, let currentPage else { return nil }
        return min(1, Double(max(0, currentPage)) / Double(total))
    }
}
