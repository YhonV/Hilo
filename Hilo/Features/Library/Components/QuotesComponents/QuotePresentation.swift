import Foundation

extension Quote {
    var sourceTitle: String {
        guard let title = bookContext?.book?.title?.trimmingCharacters(in: .whitespacesAndNewlines),
              !title.isEmpty else { return String(localized: "quote_unknown_book") }
        return title
    }

    var coverURL: String? {
        guard let cover = bookContext?.edition?.coverURL?.trimmingCharacters(in: .whitespacesAndNewlines),
              !cover.isEmpty else { return nil }
        return cover
    }

    var formattedDate: String {
        let fractional = Date.ISO8601FormatStyle(includingFractionalSeconds: true)
        guard let date = (try? fractional.parse(createdAt)) ?? (try? Date.ISO8601FormatStyle().parse(createdAt))
        else { return "" }
        return date.formatted(.dateTime.day().month(.abbreviated).year())
    }

    var fullText: String { content.trimmingCharacters(in: .whitespacesAndNewlines) }

    // Compact only the preview. Reading in full and exporting preserve paragraph breaks.
    var preview: (text: String, isTruncated: Bool) {
        let lines = fullText.split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        let excerpt = lines.prefix(4).joined(separator: "\n")
        guard lines.count > 4 || excerpt.count > 160 else { return (excerpt, false) }
        return (String(excerpt.prefix(160)) + "…", true)
    }
}
