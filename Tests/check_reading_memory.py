"""Exercise Home's quote anniversaries without an account or network access."""
from pathlib import Path
import subprocess
import tempfile

root = Path(__file__).resolve().parents[1]
checks = r"""
import Foundation

let chile = TimeZone(identifier: "America/Santiago")!
let utc = TimeZone(secondsFromGMT: 0)!
func date(_ raw: String) -> Date { try! Date(raw, strategy: .iso8601) }
let today = date("2026-12-08T02:30:00Z") // Still Dec 7 in Santiago
let windows = ReadingMemory.windows(today: today, timeZone: chile)
assert(windows.map(\.anniversary) == [.year, .sixMonths])
let year = windows[0].dates, half = windows[1].dates
assert(year == date("2025-12-07T03:00:00Z")..<date("2025-12-08T03:00:00Z"))
assert(half == date("2026-06-07T04:00:00Z")..<date("2026-06-08T04:00:00Z"))
assert(ReadingMemory.windows(today: today, timeZone: utc)[0].dates.lowerBound == date("2025-12-08T00:00:00Z"))

let book = UUID()
func quote(_ date: Date, _ text: String = "Text", bookID: UUID = book, id: UUID = UUID()) -> MemoryQuote {
    MemoryQuote(id: id, userBookId: bookID, content: text, createdAt: date)
}
func pick(_ quotes: [MemoryQuote]) -> ReadingMemory? {
    ReadingMemory.select(from: quotes, windows: windows, activeBooks: [book])
}
let first = quote(year.lowerBound)
let last = quote(year.upperBound.addingTimeInterval(-0.001))
let recent = quote(half.lowerBound)
assert(pick([recent, last, first])?.quote.id == first.id)
assert(pick([last])?.anniversary == .year)
assert(pick([quote(year.lowerBound, " \n"), quote(year.lowerBound, bookID: UUID()), recent])?.anniversary == .sixMonths)
assert(pick([quote(year.upperBound), quote(half.upperBound), quote(year.lowerBound.addingTimeInterval(-1))]) == nil)
assert(pick([]) == nil)
assert(ReadingMemory.select(from: [first], windows: windows, activeBooks: []) == nil)
let tie = quote(year.lowerBound)
assert(pick([tie, first])?.quote.id == pick([first, tie])?.quote.id)

let shortDay = ReadingMemory.windows(today: date("2027-09-06T15:00:00Z"), timeZone: chile)[0].dates
assert(shortDay.upperBound.timeIntervalSince(shortDay.lowerBound) == 23 * 3600)
let leap = ReadingMemory.windows(today: date("2024-02-29T12:00:00Z"), timeZone: utc)
assert(leap.map(\.anniversary) == [.sixMonths])
assert(leap[0].dates.lowerBound == date("2023-08-29T00:00:00Z"))
let monthEnd = ReadingMemory.windows(today: date("2026-08-31T12:00:00Z"), timeZone: utc)
assert(monthEnd.map(\.anniversary) == [.year])
let demoDay = date("2026-12-13T15:00:00Z")
let demo = ReadingMemory.example(in: ReadingMemory.windows(today: demoDay))
assert(demo?.anniversary == .sixMonths)
assert(demo?.quote.content == "Intentemos una nueva página.")
for otherDay in ["2026-12-12", "2026-12-14", "2027-06-13"] {
    assert(ReadingMemory.example(in: ReadingMemory.windows(today: date(otherDay + "T15:00:00Z"))) == nil)
}
print("PASS: six-month Home example appears only on December 13, 2026")
print("PASS: quote priority, ties, missing books, local boundaries, Chile DST and exact anniversaries")
"""

with tempfile.TemporaryDirectory(prefix="hilo-memory-") as tmp:
    path = Path(tmp)
    (path / "main.swift").write_text(checks)
    subprocess.run(["xcrun", "swiftc", "-D", "DEBUG", "-module-cache-path", str(path / "cache"),
                    "Hilo/Models/ReadingMemory.swift", str(path / "main.swift"),
                    "-o", str(path / "checks")], cwd=root, check=True)
    subprocess.run(["env", "TZ=America/Santiago", str(path / "checks")], check=True)
