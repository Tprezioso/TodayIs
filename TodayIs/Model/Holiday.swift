//
//  Holiday.swift
//  TodayIs
//
//  Created by Thomas Prezioso Jr on 4/10/21.
//

import Foundation

public struct Holiday: Identifiable, Hashable, Sendable, Codable {
    public var id: String
    public var name: String
    public var emoji: String
    public var description: String
    /// A fun suggestion for how to celebrate.
    public var celebration: String
    /// A true story about the day, checked against a source. Only some holidays have one.
    public var fact: String?
    public var date: HolidayDate
    /// True for days of remembrance, which use gentler wording. Left out of the file otherwise.
    public var isSolemn: Bool?

    public init(
        id: String,
        name: String,
        emoji: String,
        description: String,
        celebration: String,
        date: HolidayDate
    ) {
        self.id = id
        self.name = name
        self.emoji = emoji
        self.description = description
        self.celebration = celebration
        self.date = date
    }

    public var celebrationTitle: String {
        isSolemn == true ? "How to Observe" : "How to Celebrate"
    }

    public var stampButtonTitle: String {
        isSolemn == true ? "I Observed This" : "I Celebrated!"
    }

    public var stampTitle: String {
        isSolemn == true ? "Observed" : "Celebrated"
    }
}

/// When a holiday happens. In `holidays.json` this is one of:
/// - `{"month": 2, "day": 9}` for the same date every year
/// - `{"month": 11, "weekday": 5, "ordinal": 4}` for the 4th Thursday of November.
///   Weekdays run from 1 (Sunday) to 7 (Saturday), an ordinal of -1 means the last one,
///   and an optional `offset` moves the result by that many days.
/// - `{"easterOffset": -47}` for a number of days from Easter Sunday
/// - `{"orthodoxEasterOffset": 0}` for the same thing from Orthodox Easter
/// - `{"calendar": "hebrew", "month": 3, "day": 25}` for a date on another calendar:
///   `hebrew` (Tishrei is month 1 and Nisan is month 8), `chinese` or `islamic`
/// - `{"taxDay": true}` for the US tax deadline
/// - `{"dates": ["2027-10-29"], "rule": "Follows..."}` for dates that have to be looked up.
///   `Scripts/check-dates.sh` warns when a list is running out.
public enum HolidayDate: Hashable, Sendable {
    case fixed(month: Int, day: Int)
    case weekday(month: Int, weekday: Int, ordinal: Int, offset: Int)
    case easter(offset: Int)
    case orthodoxEaster(offset: Int)
    case otherCalendar(OtherCalendar, month: Int, day: Int)
    case taxDay
    case listed([String], rule: String)

    public enum OtherCalendar: String, Codable, Sendable {
        case hebrew, chinese, islamic

        var identifier: Calendar.Identifier {
            switch self {
            case .hebrew: .hebrew
            case .chinese: .chinese
            case .islamic: .islamicUmmAlQura
            }
        }
    }

    public struct MonthAndDay: Hashable, Sendable {
        public var month: Int
        public var day: Int
    }

    /// Every time this falls in the given year. Usually once, but the Islamic year is shorter
    /// than ours, so Ramadan starts twice in 2030, and a listed date can skip a year.
    public func days(in year: Int) -> [MonthAndDay] {
        // Date arithmetic only, so a fixed time zone avoids daylight saving surprises.
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt

        func moved(_ base: Date?, by offset: Int) -> [MonthAndDay] {
            guard let base, let date = calendar.date(byAdding: .day, value: offset, to: base) else { return [] }
            return [MonthAndDay(month: calendar.component(.month, from: date), day: calendar.component(.day, from: date))]
        }
        func date(_ month: Int, _ day: Int) -> Date? {
            calendar.date(from: DateComponents(year: year, month: month, day: day))
        }

        switch self {
        case let .fixed(month, day):
            return [MonthAndDay(month: month, day: day)]

        case let .weekday(month, weekday, ordinal, offset):
            let parts = DateComponents(year: year, month: month, weekday: weekday, weekdayOrdinal: ordinal)
            return moved(calendar.date(from: parts), by: offset)

        case let .easter(offset):
            let easter = Self.easterSunday(in: year)
            return moved(date(easter.month, easter.day), by: offset)

        case let .orthodoxEaster(offset):
            let easter = Self.julianEasterSunday(in: year)
            // The Julian calendar runs behind ours by 13 days until 2100.
            let gap = year / 100 - year / 400 - 2
            return moved(date(easter.month, easter.day), by: gap + offset)

        case let .otherCalendar(other, month, day):
            var otherCalendar = Calendar(identifier: other.identifier)
            otherCalendar.timeZone = .gmt
            var found: [MonthAndDay] = []
            // Up to three of the other calendar's years can touch one of ours.
            for start in [date(1, 1), date(7, 1), date(12, 31)].compactMap({ $0 }) {
                var parts = otherCalendar.dateComponents([.era, .year], from: start)
                parts.month = month
                parts.day = day
                parts.isLeapMonth = false
                guard
                    let match = otherCalendar.date(from: parts),
                    calendar.component(.year, from: match) == year
                else { continue }
                found += moved(match, by: 0).filter { !found.contains($0) }
            }
            return found

        case .taxDay:
            // Washington's Emancipation Day (April 16, or the nearest weekday) also moves the deadline.
            let april15 = date(4, 15)
            let delay = switch april15.map({ calendar.component(.weekday, from: $0) }) {
            case 6, 7: 3 // Friday or Saturday
            case 1: 2 // Sunday
            default: 0
            }
            return moved(april15, by: delay)

        case let .listed(dates, _):
            return dates.compactMap { text in
                let parts = text.split(separator: "-").compactMap { Int($0) }
                guard parts.count == 3, parts[0] == year else { return nil }
                return MonthAndDay(month: parts[1], day: parts[2])
            }
        }
    }

    /// The next days this falls on, starting with today. February 29 skips to the next leap year.
    public func upcoming(_ count: Int, from now: Date, calendar: Calendar) -> [Date] {
        let today = calendar.startOfDay(for: now)
        let year = calendar.component(.year, from: today)
        var dates: [Date] = []
        // Leap years can be 8 years apart.
        for year in year...(year + 8 * count) where dates.count < count {
            dates += days(in: year).compactMap { day in
                guard
                    let date = calendar.date(from: DateComponents(year: year, month: day.month, day: day.day)),
                    calendar.component(.day, from: date) == day.day,
                    date >= today
                else { return nil }
                return date
            }
        }
        return Array(dates.prefix(count))
    }

    /// Explains a date that moves, such as "Third Monday of January". Nil for fixed dates.
    public var rule: String? {
        switch self {
        case .fixed:
            return nil
        case let .weekday(month, weekday, ordinal, offset):
            let ordinals = [-1: "last", 1: "first", 2: "second", 3: "third", 4: "fourth", 5: "fifth"]
            var calendar = Calendar(identifier: .gregorian)
            calendar.locale = Locale(identifier: "en_US")
            let day = "\(ordinals[ordinal] ?? "\(ordinal)th") \(calendar.weekdaySymbols[weekday - 1])"
                + " of \(calendar.monthSymbols[month - 1])"
            return offset == 0 ? day.prefix(1).uppercased() + day.dropFirst() : Self.days(offset, from: "the \(day)")
        case let .easter(offset):
            return offset == 0 ? "Moves with the spring full moon" : Self.days(offset, from: "Easter")
        case let .orthodoxEaster(offset):
            return offset == 0 ? "Follows the older Julian calendar" : Self.days(offset, from: "Orthodox Easter")
        case .otherCalendar(.hebrew, _, _):
            return "Follows the Hebrew calendar"
        case .otherCalendar(.chinese, _, _):
            return "Follows the Chinese lunar calendar"
        case .otherCalendar(.islamic, _, _):
            return "Depends on the moon, so it may vary by a day"
        case .taxDay:
            return "April 15, or a few days later around weekends"
        case let .listed(_, rule):
            return rule
        }
    }

    private static func days(_ offset: Int, from day: String) -> String {
        let count = abs(offset) == 1 ? "The day" : "\(abs(offset)) days"
        return "\(count) \(offset < 0 ? "before" : "after") \(day)"
    }

    /// Western Easter, using the anonymous Gregorian algorithm.
    static func easterSunday(in year: Int) -> (month: Int, day: Int) {
        let a = year % 19
        let b = year / 100
        let c = year % 100
        let d = b / 4
        let e = b % 4
        let f = (b + 8) / 25
        let g = (b - f + 1) / 3
        let h = (19 * a + b - d - g + 15) % 30
        let i = c / 4
        let k = c % 4
        let l = (32 + 2 * e + 2 * i - h - k) % 7
        let m = (a + 11 * h + 22 * l) / 451
        let n = h + l - 7 * m + 114
        return (n / 31, n % 31 + 1)
    }

    /// Orthodox Easter as a date on the Julian calendar, using Meeus's algorithm.
    private static func julianEasterSunday(in year: Int) -> (month: Int, day: Int) {
        let d = (19 * (year % 19) + 15) % 30
        let e = (2 * (year % 4) + 4 * (year % 7) - d + 34) % 7
        let n = d + e + 114
        return (n / 31, n % 31 + 1)
    }
}

extension HolidayDate: Codable {
    private enum CodingKeys: String, CodingKey {
        case month, day, weekday, ordinal, offset, easterOffset
        case orthodoxEasterOffset, calendar, taxDay, dates, rule
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        if let offset = try container.decodeIfPresent(Int.self, forKey: .easterOffset) {
            self = .easter(offset: offset)
        } else if let offset = try container.decodeIfPresent(Int.self, forKey: .orthodoxEasterOffset) {
            self = .orthodoxEaster(offset: offset)
        } else if let calendar = try container.decodeIfPresent(OtherCalendar.self, forKey: .calendar) {
            self = .otherCalendar(
                calendar,
                month: try container.decode(Int.self, forKey: .month),
                day: try container.decode(Int.self, forKey: .day)
            )
        } else if try container.decodeIfPresent(Bool.self, forKey: .taxDay) == true {
            self = .taxDay
        } else if let dates = try container.decodeIfPresent([String].self, forKey: .dates) {
            self = .listed(dates, rule: try container.decode(String.self, forKey: .rule))
        } else if let weekday = try container.decodeIfPresent(Int.self, forKey: .weekday) {
            self = .weekday(
                month: try container.decode(Int.self, forKey: .month),
                weekday: weekday,
                ordinal: try container.decode(Int.self, forKey: .ordinal),
                offset: try container.decodeIfPresent(Int.self, forKey: .offset) ?? 0
            )
        } else {
            self = .fixed(
                month: try container.decode(Int.self, forKey: .month),
                day: try container.decode(Int.self, forKey: .day)
            )
        }
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case let .fixed(month, day):
            try container.encode(month, forKey: .month)
            try container.encode(day, forKey: .day)
        case let .weekday(month, weekday, ordinal, offset):
            try container.encode(month, forKey: .month)
            try container.encode(weekday, forKey: .weekday)
            try container.encode(ordinal, forKey: .ordinal)
            if offset != 0 { try container.encode(offset, forKey: .offset) }
        case let .easter(offset):
            try container.encode(offset, forKey: .easterOffset)
        case let .orthodoxEaster(offset):
            try container.encode(offset, forKey: .orthodoxEasterOffset)
        case let .otherCalendar(calendar, month, day):
            try container.encode(calendar, forKey: .calendar)
            try container.encode(month, forKey: .month)
            try container.encode(day, forKey: .day)
        case .taxDay:
            try container.encode(true, forKey: .taxDay)
        case let .listed(dates, rule):
            try container.encode(dates, forKey: .dates)
            try container.encode(rule, forKey: .rule)
        }
    }
}
