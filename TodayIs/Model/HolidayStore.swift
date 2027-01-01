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

    /// Holidays on a date. People's own come first, then ones that move each year
    /// (like Thanksgiving), then the rest in the order they appear in the file.
    public func holidays(month: Int, day: Int, year: Int) -> [Holiday] {
        let matches = holidays.filter { holiday in
            holiday.date.days(in: year).contains { $0.month == month && $0.day == day }
        }
        let isFixed = { (holiday: Holiday) in
            if case .fixed = holiday.date { true } else { false }
        }
        let own = matches.filter(\.isCustom)
        let rest = matches.filter { !$0.isCustom }
        return own + rest.filter { !isFixed($0) } + rest.filter(isFixed)
    }

    public func holidays(on date: Date, timeZone: TimeZone = .current) -> [Holiday] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let components = calendar.dateComponents([.year, .month, .day], from: date)
        return holidays(month: components.month!, day: components.day!, year: components.year!)
    }
}
