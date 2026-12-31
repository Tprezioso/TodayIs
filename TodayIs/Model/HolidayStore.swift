//
//  HolidayStore.swift
//  TodayIs
//

import Foundation

/// Every holiday in the app, loaded from the `holidays.json` bundled with each target.
public struct HolidayStore: Sendable {
    public let holidays: [Holiday]

    public init(holidays: [Holiday]) {
        self.holidays = holidays
    }

    public init(contentsOf url: URL) throws {
        holidays = try JSONDecoder().decode([Holiday].self, from: Data(contentsOf: url))
    }

    public static let bundled: HolidayStore = {
        guard let url = Bundle.main.url(forResource: "holidays", withExtension: "json") else {
            assertionFailure("holidays.json is missing from the bundle")
            return HolidayStore(holidays: [])
        }
        do {
            return try HolidayStore(contentsOf: url)
        } catch {
            assertionFailure("holidays.json could not be read: \(error)")
            return HolidayStore(holidays: [])
        }
    }()

    /// Holidays on a date. Ones that move each year (like Thanksgiving) come first,
    /// then the rest in the order they appear in the file.
    public func holidays(month: Int, day: Int, year: Int) -> [Holiday] {
        let matches = holidays.filter { holiday in
            guard let date = holiday.date.monthAndDay(in: year) else { return false }
            return date.month == month && date.day == day
        }
        let isFixed = { (holiday: Holiday) in
            if case .fixed = holiday.date { true } else { false }
        }
        return matches.filter { !isFixed($0) } + matches.filter(isFixed)
    }

    public func holidays(on date: Date, timeZone: TimeZone = .current) -> [Holiday] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let components = calendar.dateComponents([.year, .month, .day], from: date)
        return holidays(month: components.month!, day: components.day!, year: components.year!)
    }
}
