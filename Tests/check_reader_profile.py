"""Run the profile aggregation and selection code with isolated library fixtures."""
import os
from pathlib import Path
import subprocess
import tempfile

root = Path(__file__).resolve().parents[1]
service = (root / 'Hilo/Services/LibraryService.swift').read_text()
models = service[service.index('struct LibraryStatus:'):service.index('struct UpdateBookProgressParams:')]
checks = r"""
func entry(_ status: BookStatus, _ date: String?, _ pages: Int?) -> UserLibraryBook {
    UserLibraryBook(userBookId: UUID(), userId: UUID(), bookId: UUID(), editionId: UUID(),
        statusId: status.id, currentPage: pages, startedAt: nil, finishedAt: date,
        book: LibraryBook(title: "Book", bookAuthors: []),
        edition: LibraryBookEdition(isbn: nil, numberOfPages: 100, publisher: nil,
                                   publishedDate: nil, coverUrl: nil),
        status: LibraryStatus(name: status.rawValue))
}
let today = ReadingDay.parse("2026-12-13")!
let first = entry(.read, "2026-01-01", 100)
let last = entry(.read, "2026-12-08T19:00:00.000Z", 100)
let old = entry(.read, "2026-01-01T01:00:00Z", 100) // December 31 in Santiago
let missing = entry(.read, nil, 100)
let current = entry(.reading, "2026-03-10", 25)
let planned = entry(.toRead, nil, nil)
let books = [missing, first, planned, current, last, old]
let summary = ProfileReadingSummary(books: books, today: today)
assert(summary.year == 2026 && summary.history.count == 4)
assert(summary.thisYear.map(\.book.userBookId) == [last.userBookId, first.userBookId])
assert(summary.history.last?.book.userBookId == missing.userBookId)
assert(summary.pagesRead == 425 && summary.pagesRemaining == 175)
assert(summary.readingCount == 1 && summary.toReadCount == 1)
assert(ProfileReadingSummary(books: books, today: ReadingDay.parse("2027-01-01")!).thisYear.isEmpty)
assert(ProfileReadingSummary(books: []).history.isEmpty)

let account = UUID(), other = UUID()
let suite = "hilo.test.\(UUID())"
let prefs = UserDefaults(suiteName: suite)!
defer { prefs.removePersistentDomain(forName: suite) }
let choices = ProfileChoices(favorites: [current.userBookId, first.userBookId], quoteID: UUID())
choices.save(for: account, defaults: prefs)
assert(ProfileChoices.load(for: account, defaults: prefs) == choices)
assert(ProfileChoices.load(for: other, defaults: prefs) == ProfileChoices())
assert(choices.books(in: books).map(\.userBookId) == choices.favorites)
assert(choices.books(in: [first]).map(\.userBookId) == [first.userBookId])
ProfileChoices().save(for: account, defaults: prefs)
assert(ProfileChoices.load(for: account, defaults: prefs) == ProfileChoices())

func event(_ day: String, _ kind: String) throws -> CalendarActivity {
    let row: [String: Any] = [
        "date": day, "activity_type": kind, "activity_content": "",
        "user_book_id": current.userBookId.uuidString,
        "book": ["book_id": current.bookId.uuidString, "title": current.book.title]
    ]
    return try JSONDecoder().decode(CalendarActivity.self, from: JSONSerialization.data(withJSONObject: row))
}
var period = ProfileActivity(today: today)
let days = period.weeks.flatMap { $0 }
assert(days.count == 112 && Set(days).count == 112)
assert(days.contains(ReadingDay.parse("2026-09-06")!))
try period.record([event("2026-09-06","started"),event("2026-12-13","progress"),
                   event("2026-12-13","finished"),event("2026-12-12","quote"),
                   event("2026-12-14","progress"),event("2026-01-01","started")])
assert(period.counts.count == 2 && period.counts[today] == 2)
period.record([])
assert(period.counts.isEmpty)
print("PASS: annual shelf, local dates, history, totals, activity, account isolation and saved selections")
"""
with tempfile.TemporaryDirectory(prefix='hilo-profile-') as tmp:
    path = Path(tmp)
    (path / 'main.swift').write_text('import Foundation\n' + models + checks)
    subprocess.run(['xcrun', 'swiftc', '-module-cache-path', str(path/'cache'),
                    'Hilo/Models/BookStatus.swift', 'Hilo/Models/CalendarActivity.swift',
                    'Hilo/Features/Profile/ViewModels/ProfileViewModel.swift',
                    str(path/'main.swift'), '-o', str(path/'checks')], cwd=root, check=True)
    subprocess.run([str(path/'checks')], env={**os.environ, "TZ": "America/Santiago"}, check=True)
