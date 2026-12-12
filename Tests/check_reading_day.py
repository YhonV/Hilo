"""Calendar rows must keep their local date across DST and year boundaries."""
import os
from pathlib import Path
import subprocess
import tempfile

root = Path(__file__).resolve().parents[1]
source = r"""
import Foundation
let calendar = Calendar(identifier: .gregorian)
for day in ["2026-09-06", "2024-02-29", "2026-12-31", "2027-01-01"] {
    let date = ReadingDay.parse(day)!
    let c = calendar.dateComponents([.year, .month, .day], from: date)
    assert(String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!) == day)
    assert(date == calendar.startOfDay(for: date))
}
assert(ReadingDay.parse("2025-02-29") == nil)
assert(ReadingDay.parse("2026-04-31") == nil)
assert(ReadingDay.parse("") == nil)
print("PASS: local calendar days, DST, leap year and invalid dates", calendar.timeZone.identifier)
"""
with tempfile.TemporaryDirectory(prefix="hilo-dates-") as tmp:
    path = Path(tmp)
    (path / "main.swift").write_text(source)
    subprocess.run(["xcrun", "swiftc", "-module-cache-path", str(path / "cache"),
                    "Hilo/Models/CalendarActivity.swift", str(path / "main.swift"),
                    "-o", str(path / "checks")], cwd=root, check=True)
    for zone in ("America/Santiago", "UTC"):
        subprocess.run([str(path / "checks")], env={**os.environ, "TZ": zone}, check=True)
