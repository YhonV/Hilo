import Foundation

/// One snapshot for the summary, annual shelf and history. An undated book
/// counts as read, but cannot be attributed to a particular year.
struct ProfileReadingSummary {
    struct Completion {
        let book: UserLibraryBook
        let date: Date?
    }

    let year: Int
    let history: [Completion]
    let thisYear: [Completion]
    let readingCount: Int
    let toReadCount: Int
    let pagesRead: Int
    let pagesRemaining: Int

    init(books: [UserLibraryBook], today: Date = .now, calendar: Calendar = .autoupdatingCurrent) {
        year = calendar.component(.year, from: today)
        readingCount = books.filter { $0.statusId == BookStatus.reading.id }.count
        toReadCount = books.filter { $0.statusId == BookStatus.toRead.id }.count
        pagesRead = books.compactMap(\.currentPage).reduce(0, +)
        pagesRemaining = books.reduce(0) { total, book in
            guard let pages = book.edition.numberOfPages, pages > 0 else { return total }
            return total + max(pages - (book.currentPage ?? 0), 0)
        }
        history = books.filter { $0.statusId == BookStatus.read.id }.map { book in
            Completion(book: book, date: book.finishedAt.flatMap(Self.parseDate))
        }.sorted { ($0.date ?? .distantPast) > ($1.date ?? .distantPast) }
        thisYear = history.filter { item in
            guard let date = item.date else { return false }
            return calendar.isDate(date, equalTo: today, toGranularity: .year)
        }
    }

    nonisolated private static func parseDate(_ value: String) -> Date? {
        if value.count == 10 { return ReadingDay.parse(value) }
        return (try? Date.ISO8601FormatStyle(includingFractionalSeconds: true).parse(value))
            ?? (try? Date.ISO8601FormatStyle().parse(value))
    }
}

/// Store references only. Titles, quote text and progress always come from the live library.
struct ProfileChoices: Codable, Equatable {
    var favorites: [UUID] = []
    var quoteID: UUID?

    static func key(for userID: UUID) -> String { "profileChoices.\(userID.uuidString)" }

    static func load(for userID: UUID, defaults: UserDefaults = .standard) -> Self {
        guard let data = defaults.data(forKey: key(for: userID)),
              let choices = try? JSONDecoder().decode(Self.self, from: data) else { return Self() }
        return choices
    }

    func save(for userID: UUID, defaults: UserDefaults = .standard) {
        defaults.set(try? JSONEncoder().encode(self), forKey: Self.key(for: userID))
    }

    func books(in library: [UserLibraryBook]) -> [UserLibraryBook] {
        let byID = Dictionary(uniqueKeysWithValues: library.map { ($0.userBookId, $0) })
        return favorites.compactMap { byID[$0] }
    }
}

struct ProfileActivity {
    let weeks: [[Date]]
    let today: Date
    var counts: [Date: Int] = [:]

    init(today: Date, calendar: Calendar = .autoupdatingCurrent) {
        self.today = calendar.startOfDay(for: today)
        let start = calendar.dateInterval(of: .weekOfYear, for: today)?.start ?? today
        weeks = (-15...0).map { week in
            (0..<7).compactMap { day in
                calendar.date(byAdding: .day, value: 7 * week + day, to: start)
                    .map { calendar.startOfDay(for: $0) }
            }
        }
    }

    mutating func record(_ activities: [CalendarActivity], calendar: Calendar = .autoupdatingCurrent) {
        counts = [:]
        guard let first = weeks.first?.first else { return }
        for activity in activities where activity.activityType != .quote {
            let day = calendar.startOfDay(for: activity.date)
            if day >= first && day <= today { counts[day, default: 0] += 1 }
        }
    }
}
