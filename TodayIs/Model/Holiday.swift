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
    /// An optional page with more information.
    public var url: URL?
    public var date: HolidayDate
    /// True for days of remembrance, which use gentler wording. Left out of the file otherwise.
    public var isSolemn: Bool?

    public init(
        id: String,
        name: String,
        emoji: String,
        description: String,
        celebration: String,
        url: URL? = nil,
        date: HolidayDate
    ) {
        self.id = id
        self.name = name
        self.emoji = emoji
        self.description = description
        self.celebration = celebration
        self.url = url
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
public enum HolidayDate: Hashable, Sendable {
    case fixed(month: Int, day: Int)
    case weekday(month: Int, weekday: Int, ordinal: Int, offset: Int)
    case easter(offset: Int)

    /// The month and day this falls on in the given year.
    public func monthAndDay(in year: Int) -> (month: Int, day: Int)? {
        // Date arithmetic only, so a fixed time zone avoids daylight saving surprises.
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt

        let base: Date?
        let offset: Int
        switch self {
        case let .fixed(month, day):
            return (month, day)
        case let .weekday(month, weekday, ordinal, weekdayOffset):
            base = calendar.date(
                from: DateComponents(year: year, month: month, weekday: weekday, weekdayOrdinal: ordinal)
            )
            offset = weekdayOffset
        case let .easter(easterOffset):
            let easter = Self.easterSunday(in: year)
            base = calendar.date(from: DateComponents(year: year, month: easter.month, day: easter.day))
            offset = easterOffset
        }

        guard let base, let date = calendar.date(byAdding: .day, value: offset, to: base) else { return nil }
        return (calendar.component(.month, from: date), calendar.component(.day, from: date))
    }

    /// The next days this falls on, starting with today. February 29 skips to the next leap year.
    public func upcoming(_ count: Int, from now: Date, calendar: Calendar) -> [Date] {
        let today = calendar.startOfDay(for: now)
        let year = calendar.component(.year, from: today)
        // Leap years can be 8 years apart.
        return (year...(year + 8 * count)).lazy.compactMap { year -> Date? in
            guard let day = monthAndDay(in: year) else { return nil }
            let parts = DateComponents(year: year, month: day.month, day: day.day)
            guard
                let date = calendar.date(from: parts),
                calendar.component(.day, from: date) == day.day,
                date >= today
            else { return nil }
            return date
        }
        .prefix(count)
        .map { $0 }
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
}

extension HolidayDate: Codable {
    private enum CodingKeys: String, CodingKey {
        case month, day, weekday, ordinal, offset, easterOffset
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        if let offset = try container.decodeIfPresent(Int.self, forKey: .easterOffset) {
            self = .easter(offset: offset)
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
        }
    }
}
