"""Verify that the Library filters never change the shared recency snapshot."""
from pathlib import Path
import subprocess
import tempfile

root = Path(__file__).resolve().parents[1]
service = (root / 'Hilo/Services/LibraryService.swift').read_text()
models = service[service.index('struct LibraryStatus:'):service.index('struct UpdateBookProgressParams:')]
checks = r"""
func book(_ title: String, _ author: String, _ status: BookStatus,
          _ current: Int? = nil, _ pages: Int? = nil) -> UserLibraryBook {
    UserLibraryBook(userBookId: UUID(), userId: UUID(), bookId: UUID(), editionId: UUID(),
        statusId: status.id, currentPage: current, startedAt: nil, finishedAt: nil,
        book: LibraryBook(title: title, bookAuthors: [LibraryBookAuthor(author: LibraryAuthor(name: author))]),
        edition: LibraryBookEdition(isbn: nil, numberOfPages: pages, publisher: nil,
                                   publishedDate: nil, coverUrl: nil),
        status: LibraryStatus(name: status.rawValue))
}
let late = book("Tomo 10", "Ana", .read, 210, 210)
let early = book("Tomo 2", "Ana", .toRead, 0, 200)
let reading = book("ABC", "Zoe", .reading, 20, 100)
let library = [late, reading, early]
let original = library.map(\.userBookId)
func ids(_ order: LibraryOrder, _ status: BookStatus? = nil) -> [UUID] {
    order.books(in: library, status: status).map(\.userBookId)
}
assert(ids(.title) == [reading.userBookId, early.userBookId, late.userBookId])
assert(ids(.author) == [late.userBookId, early.userBookId, reading.userBookId])
assert(ids(.recent) == original)
assert(ids(.title, .reading) == [reading.userBookId])
assert(ids(.recent, .toRead) == [early.userBookId])
assert(ids(.author, .read) == [late.userBookId])
assert(LibraryOrder.recent.books(in: [early, late], status: nil).count == 2)
assert(LibraryOrder.recent.books(in: [early, late], status: .reading).isEmpty)
assert(LibraryOrder.recent.books(in: [], status: nil).isEmpty)
assert(reading.readingFraction == 0.2)
assert(late.readingFraction == nil && early.readingFraction == nil)
assert(book("A", "B", .reading, 20, 0).readingFraction == nil)
assert(book("A", "B", .reading, 20).readingFraction == nil)
assert(book("A", "B", .reading, -1, 10).readingFraction == 0)
assert(book("A", "B", .reading, 11, 10).readingFraction == 1)
print("PASS: all books, status filters, recency, natural title sort, stable author sort and reading progress")
"""
with tempfile.TemporaryDirectory(prefix='hilo-shelf-') as tmp:
    path = Path(tmp)
    (path / 'main.swift').write_text('import Foundation\n' + models + checks)
    subprocess.run(['xcrun', 'swiftc', '-module-cache-path', str(path/'cache'),
                    'Hilo/Models/BookStatus.swift', 'Hilo/Features/Library/LibraryShelf.swift',
                    str(path/'main.swift'), '-o', str(path/'checks')], cwd=root, check=True)
    subprocess.run([str(path/'checks')], check=True)
