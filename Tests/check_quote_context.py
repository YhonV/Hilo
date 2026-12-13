"""Check quote decoding for joined profile data and plain insert/update responses."""
from pathlib import Path
import subprocess
import tempfile

root = Path(__file__).resolve().parents[1]
source = (root / 'Hilo/Models/Quote.swift').read_text()
source += (root / 'Hilo/Features/Library/Components/QuotesComponents/QuotePresentation.swift').read_text()
source += r'''
@main struct Checks {
    static func main() throws {
        let base: [String: Any] = [
            "id": UUID().uuidString, "user_book_id": UUID().uuidString,
            "content": "Quote", "page_number": 12, "source_type": "manual",
            "created_at": "2026-10-22T12:00:00Z", "updated_at": "2026-10-22T12:00:00Z"
        ]
        func decode(_ object: [String: Any]) throws -> Quote {
            try JSONDecoder().decode(Quote.self, from: JSONSerialization.data(withJSONObject: object))
        }
        assert(try decode(base).bookContext == nil)
        var joined = base
        joined["user_book"] = ["books": ["title": "Book title"],
                               "book_editions": ["cover_url": "https://example.com/cover.jpg", "number_of_pages": 250]]
        let quote = try decode(joined)
        assert(quote.bookContext?.book?.title == "Book title")
        assert(quote.bookContext?.edition?.numberOfPages == 250)
        assert(quote.pageNumber == 12)
        var multiline = quote
        multiline.content = "Uno\n\nDos\n \nTres\n\nCuatro"
        assert(multiline.preview.text == "Uno\nDos\nTres\nCuatro")
        assert(!multiline.preview.isTruncated)
        assert(multiline.fullText == multiline.content)
        multiline.content += "\nCinco"
        assert(multiline.preview.isTruncated && multiline.preview.text.hasSuffix("Cuatro…"))
        multiline.content = String(repeating: "á", count: 161)
        assert(multiline.preview.isTruncated && multiline.preview.text.count == 161)
        assert(multiline.fullText == multiline.content)
        print("PASS: compact previews, genuine truncation and original quote text")
        joined["user_book"] = ["books": ["title": "Book without cover"], "book_editions": NSNull()]
        let noCover = try decode(joined)
        assert(noCover.bookContext?.book?.title == "Book without cover")
        assert(noCover.bookContext?.edition == nil)
        joined["user_book"] = NSNull()
        let missing = try decode(joined)
        assert(missing.bookContext == nil)
        let cleared = try JSONSerialization.jsonObject(with: JSONEncoder().encode(
            UpdateQuoteParams(content: "Edited", pageNumber: nil)
        )) as! [String: Any]
        assert(cleared["page_number"] is NSNull, "Clearing a page must send null, not omit the field")
        let numbered = try JSONSerialization.jsonObject(with: JSONEncoder().encode(
            UpdateQuoteParams(content: "Edited", pageNumber: 42)
        )) as! [String: Any]
        assert(numbered["page_number"] as? Int == 42)
        print("PASS: clearing and setting quote pages")
        print("PASS: plain quotes, joined book/edition, missing cover and unavailable book relation")
    }
}
'''
source = source.replace('assert(try decode(base).bookContext == nil)', 'let plain = try decode(base)\n        assert(plain.bookContext == nil)')
with tempfile.TemporaryDirectory(prefix='hilo-quotes-') as tmp:
    path = Path(tmp)
    (path / 'Checks.swift').write_text(source)
    subprocess.run(['xcrun', 'swiftc', '-parse-as-library', '-module-cache-path', str(path / 'cache'), str(path / 'Checks.swift'), '-o', str(path / 'checks')], check=True)
    subprocess.run([str(path / 'checks')], check=True)
