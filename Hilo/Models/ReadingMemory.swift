import Foundation

nonisolated struct MemoryQuote: Decodable {
    let id: UUID
    let userBookId: UUID
    let content: String
    let createdAt: Date

    enum CodingKeys: String, CodingKey {
        case id, content
        case userBookId = "user_book_id"
        case createdAt = "created_at"
    }
}

nonisolated struct ReadingMemory {
    enum Anniversary: Int, CaseIterable {
        case year = 12
        case sixMonths = 6
    }

    struct Window: Equatable {
        let anniversary: Anniversary
        let dates: Range<Date>
    }

    let quote: MemoryQuote
    let anniversary: Anniversary

    #if DEBUG
    // Local fixture for Home on December 13, 2026. Never insert it into the library.
    static let exampleQuote = MemoryQuote(
        id: UUID(), userBookId: UUID(), content: "Intentemos una nueva página.",
        createdAt: Calendar(identifier: .gregorian).date(
            from: DateComponents(year: 2026, month: 6, day: 13, hour: 12)
        )!
    )

    static func example(in windows: [Window]) -> ReadingMemory? {
        select(from: [exampleQuote], windows: windows.filter { $0.anniversary == .sixMonths },
               activeBooks: [exampleQuote.userBookId])
    }
    #endif

    static func windows(today: Date = Date(), timeZone: TimeZone = .current) -> [Window] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let day = calendar.component(.day, from: today)
        return Anniversary.allCases.compactMap { anniversary in
            // Adding months can clamp the 31st or Feb 29 to a different day.
            guard let past = calendar.date(byAdding: .month, value: -anniversary.rawValue, to: today),
                  calendar.component(.day, from: past) == day,
                  let interval = calendar.dateInterval(of: .day, for: past) else { return nil }
            return Window(anniversary: anniversary, dates: interval.start..<interval.end)
        }
    }

    static func select(from quotes: [MemoryQuote], windows: [Window],
                       activeBooks: Set<UUID>) -> ReadingMemory? {
        for window in windows {
            let match = quotes.filter {
                window.dates.contains($0.createdAt) && activeBooks.contains($0.userBookId)
                    && !$0.content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            }.min {
                if $0.createdAt == $1.createdAt { return $0.id < $1.id }
                return $0.createdAt < $1.createdAt
            }
            if let match { return ReadingMemory(quote: match, anniversary: window.anniversary) }
        }
        return nil
    }
}
