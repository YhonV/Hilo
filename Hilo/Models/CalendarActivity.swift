//
//  CalendarAcitivity.swift
//  Hilo
//
//  Created by Cactu on 02-10-26.
//
import SwiftUI
import Foundation

/// Database calendar days have no UTC offset. Decode them in the reader's time zone.
nonisolated enum ReadingDay {
    static func parse(_ value: String) -> Date? {
        let parts = value.split(separator: "-", omittingEmptySubsequences: false)
        guard parts.count == 3, parts[0].count == 4, parts[1].count == 2, parts[2].count == 2,
              let year = Int(parts[0]), let month = Int(parts[1]), let day = Int(parts[2]) else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .autoupdatingCurrent
        // Midnight can be skipped on the first day of daylight saving time.
        let components = DateComponents(year: year, month: month, day: day, hour: 12)
        guard components.isValidDate(in: calendar), let date = calendar.date(from: components) else { return nil }
        return calendar.startOfDay(for: date)
    }
}

struct CalendarActivity: Decodable {
    var date: Date
    var userBookId: UUID
    var book: CalendarBook
    var activityType: ActivityType
    var activityContent: String

    enum CodingKeys: String, CodingKey {
        case date
        case userBookId = "user_book_id"
        case book
        case activityType = "activity_type"
        case activityContent = "activity_content"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)

        let dateString = try container.decode(String.self, forKey: .date)

        guard let parsedDate = ReadingDay.parse(dateString) else {
            throw DecodingError.dataCorruptedError(
                forKey: .date,
                in: container,
                debugDescription: "Fecha inválida: \(dateString)"
            )
        }

        date = parsedDate
        userBookId = try container.decode(UUID.self, forKey: .userBookId)
        book = try container.decode(CalendarBook.self, forKey: .book)
        activityType = try container.decode(ActivityType.self, forKey: .activityType)
        activityContent = try container.decode(String.self, forKey: .activityContent)
    }
}

enum ActivityType: String, Decodable {
    case started
    case progress
    case finished
    case quote
}

struct CalendarBook: Decodable {
    var bookId: UUID
    var title: String
    var cover: String?

    enum CodingKeys: String, CodingKey {
        case bookId = "book_id"
        case title
        case cover = "cover_url"
    }
}


struct GetCalendarActivitiesParams: Encodable {
    let startDate: String
    let endDate: String

    enum CodingKeys: String, CodingKey {
        case startDate = "p_start_date"
        case endDate = "p_end_date"
    }
}
