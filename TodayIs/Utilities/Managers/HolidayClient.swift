//
//  HolidayClient.swift
//  TodayIs
//
//  Created by Thomas Prezioso Jr on 10/19/23.
//

import Dependencies
import Foundation

public struct HolidayClient: Sendable {
    public var getCurrentHoliday: @Sendable (_ isToday: Bool) async throws -> [Holiday]
    /// Holidays for a day in the current year.
    public var getMonthsHolidays: @Sendable (_ month: Int, _ day: Int) async throws -> [Holiday]
}

extension HolidayClient: DependencyKey {
    public static var liveValue: HolidayClient {
        HolidayClient(
            getCurrentHoliday: { isToday in
                @Dependency(\.date.now) var now
                @Dependency(\.timeZone) var timeZone
                var calendar = Calendar(identifier: .gregorian)
                calendar.timeZone = timeZone
                let date = isToday ? now : calendar.date(byAdding: .day, value: 1, to: now)!
                return HolidayStore.bundled.holidays(on: date, timeZone: timeZone)
            },
            getMonthsHolidays: { month, day in
                @Dependency(\.date.now) var now
                @Dependency(\.timeZone) var timeZone
                var calendar = Calendar(identifier: .gregorian)
                calendar.timeZone = timeZone
                let today = calendar.dateComponents([.year, .month, .day], from: now)
                // A date that has passed shows next year's holidays, which is when it comes around again.
                let hasPassed = (month, day) < (today.month!, today.day!)
                let year = today.year! + (hasPassed ? 1 : 0)
                return HolidayStore.bundled.holidays(month: month, day: day, year: year)
            }
        )
    }

    public static var previewValue: HolidayClient {
        HolidayClient(
            getCurrentHoliday: { _ in Holiday.samples },
            getMonthsHolidays: { _, _ in Holiday.samples }
        )
    }

    public static var testValue: HolidayClient { previewValue }
}

extension Holiday {
    public static let samples = [
        Holiday(
            id: "pizza-day",
            name: "National Pizza Day",
            emoji: "🍕",
            description: "A circle, cut into triangles, delivered in a square. Perfection.",
            celebration: "Order a topping you've never dared to try.",
            date: .fixed(month: 2, day: 9)
        ),
        Holiday(
            id: "toothache-day",
            name: "Toothache Day",
            emoji: "🦷",
            description: "A suspicious holiday to follow so much chocolate season.",
            celebration: "Floss like your dentist is watching.",
            date: .fixed(month: 2, day: 9)
        ),
    ]
}

extension DependencyValues {
    public var currentHolidayClient: HolidayClient {
        get { self[HolidayClient.self] }
        set { self[HolidayClient.self] = newValue }
    }
}
