//
//  HolidayStoreTests.swift
//  TodayIsTests
//

import Foundation
import Testing
@testable import TodayIs

struct HolidayDataTests {
    let store = HolidayStore.bundled

    @Test func everyDateHasAtLeastFourHolidays() {
        let daysInMonth = [31, 29, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
        for (index, days) in daysInMonth.enumerated() {
            for day in 1...days {
                let fixed = store.holidays.filter { $0.date == .fixed(month: index + 1, day: day) }
                #expect(fixed.count >= 4, "\(index + 1)/\(day) has \(fixed.count)")
            }
        }
    }

    @Test func idsAreUnique() {
        let repeated = Dictionary(grouping: store.holidays, by: \.id).filter { $0.value.count > 1 }.keys
        #expect(repeated.isEmpty)
    }

    @Test func noHolidayAppearsTwiceOnOneDate() {
        let repeated = Dictionary(grouping: store.holidays) { "\($0.name.lowercased())|\($0.date)" }
            .filter { $0.value.count > 1 }.keys
        #expect(repeated.isEmpty)
    }

    @Test func allTextIsFilledIn() {
        for holiday in store.holidays {
            for text in [holiday.name, holiday.emoji, holiday.description, holiday.celebration] {
                #expect(!text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, "\(holiday.id)")
            }
        }
    }

    @Test func movingHolidaysAlwaysResolve() {
        for holiday in store.holidays {
            for year in 2026...2050 {
                #expect(holiday.date.monthAndDay(in: year) != nil, "\(holiday.id) \(year)")
            }
        }
    }

    @Test(arguments: [
        ("Thanksgiving", 2026, 11, 26), ("Thanksgiving", 2027, 11, 25),
        ("Black Friday", 2024, 11, 29), ("Mother's Day", 2027, 5, 9),
        ("Memorial Day", 2027, 5, 31), ("Labor Day", 2027, 9, 6),
        ("Election Day", 2027, 11, 2), ("Election Day", 2022, 11, 8),
        ("Mardi Gras", 2027, 2, 9), ("Easter", 2027, 3, 28), ("Easter", 2026, 4, 5),
    ])
    func movingHolidayFallsOn(name: String, year: Int, month: Int, day: Int) {
        #expect(store.holidays(month: month, day: day, year: year).contains { $0.name == name })
    }
}

struct HolidayDateTests {
    @Test(arguments: [(2024, 3, 31), (2025, 4, 20), (2026, 4, 5), (2027, 3, 28), (2038, 4, 25)])
    func easter(year: Int, month: Int, day: Int) {
        #expect(HolidayDate.easterSunday(in: year) == (month, day))
    }

    @Test func todayUsesTheLocalTimeZone() throws {
        // 03:00 UTC on New Year's Day is still New Year's Eve in New York.
        let date = try Date("2027-01-01T03:00:00Z", strategy: .iso8601)
        let newYork = try #require(TimeZone(identifier: "America/New_York"))
        let holidays = HolidayStore.bundled.holidays(on: date, timeZone: newYork)
        #expect(holidays.contains { $0.name == "New Year's Eve" })
        #expect(!holidays.contains { $0.name == "New Year's Day" })
    }

    @Test func movingHolidaysComeFirst() {
        let fixed = Holiday(id: "a", name: "A", emoji: "A", description: "A", celebration: "A", date: .fixed(month: 11, day: 25))
        var moving = fixed
        moving.id = "b"
        moving.date = .weekday(month: 11, weekday: 5, ordinal: 4, offset: 0)
        let store = HolidayStore(holidays: [fixed, moving])
        #expect(store.holidays(month: 11, day: 25, year: 2027).map(\.id) == ["b", "a"])
    }
}
