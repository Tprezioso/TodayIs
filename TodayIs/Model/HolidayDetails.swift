//
//  HolidayDetails.swift
//  TodayIs
//

import Foundation

/// Everything on the detail screen that depends on today's date.
struct HolidayDetails: Equatable {
    var date: Date
    var countdown: String
    var isToday: Bool
    var rule: String?
    var year: Int
    /// The other holidays on that same day.
    var others: [Holiday]
    /// The next few times after `date`.
    var later: [Date]

    init(holiday: Holiday, now: Date = Date(), calendar: Calendar = .localGregorian, store: HolidayStore = .bundled) {
        let dates = holiday.date.upcoming(4, from: now, calendar: calendar)
        date = dates.first ?? now
        later = Array(dates.dropFirst())
        rule = holiday.date.rule
        year = calendar.component(.year, from: date)
        others = store.holidays(on: date, timeZone: calendar.timeZone).filter { $0.id != holiday.id }

        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: date).day ?? 0
        isToday = days <= 0
        countdown = switch days {
        case ...0: "Today"
        case 1: "Tomorrow"
        default: "In \(days) days"
        }
    }

    /// The holidays are written in English, so their dates are too.
    static func format(_ date: Date, _ format: String) -> String {
        let formatter = DateFormatter()
        formatter.calendar = .localGregorian
        formatter.locale = Locale(identifier: "en_US")
        formatter.dateFormat = format
        return formatter.string(from: date)
    }
}

extension Calendar {
    static var localGregorian: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        return calendar
    }
}
