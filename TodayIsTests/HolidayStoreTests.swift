//
//  HolidayStoreTests.swift
//  TodayIsTests
//

import Dependencies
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

    @Test func factsAreLoadedAndShort() {
        let facts = store.holidays.compactMap(\.fact)
        #expect(facts.count >= 100)
        #expect(facts.allSatisfy { !$0.isEmpty && $0.count <= 140 })
    }

    @Test func movingHolidaysAlwaysResolve() {
        for holiday in store.holidays {
            // Listed dates have to be looked up, so they only go so far.
            if case .listed = holiday.date { continue }
            for year in 2026...2050 {
                #expect(!holiday.date.days(in: year).isEmpty, "\(holiday.id) \(year)")
            }
        }
    }

    @Test(arguments: [
        ("Thanksgiving", 2026, 11, 26), ("Thanksgiving", 2027, 11, 25),
        ("Black Friday", 2024, 11, 29), ("Mother's Day", 2027, 5, 9),
        ("Memorial Day", 2027, 5, 31), ("Labor Day", 2027, 9, 6),
        ("Election Day", 2027, 11, 2), ("Election Day", 2022, 11, 8),
        ("Mardi Gras", 2027, 2, 9), ("Easter", 2027, 3, 28), ("Easter", 2026, 4, 5),
        ("Good Friday", 2027, 3, 26), ("Ash Wednesday", 2027, 2, 10), ("Orthodox Easter", 2027, 5, 2),
        ("Hanukkah Begins", 2027, 12, 25), ("Passover Begins", 2027, 4, 22),
        ("Rosh Hashanah", 2028, 9, 21), ("Yom Kippur", 2027, 10, 11),
        ("Lunar New Year", 2027, 2, 6), ("Lunar New Year", 2028, 1, 26),
        ("Ramadan Begins", 2027, 2, 8), ("Eid al-Fitr", 2027, 3, 9), ("Eid al-Adha", 2028, 5, 5),
        ("Ramadan Begins", 2030, 1, 5), ("Ramadan Begins", 2030, 12, 26),
        ("Diwali", 2027, 10, 29), ("Holi", 2027, 3, 22), ("Inauguration Day", 2029, 1, 20),
        ("Tax Day", 2022, 4, 18), ("Tax Day", 2023, 4, 18), ("Tax Day", 2018, 4, 17),
        ("Tax Day", 2027, 4, 15), ("Tax Day", 2028, 4, 18), ("Tax Day", 2029, 4, 17),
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

    @Test func everyKindOfDateSurvivesSaving() throws {
        let dates = Set(HolidayStore.bundled.holidays.map(\.date))
        #expect(try JSONDecoder().decode(Set<HolidayDate>.self, from: JSONEncoder().encode(dates)) == dates)
    }

    @Test func aHolidayCanFallTwiceInOneYear() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let start = try #require(calendar.date(from: DateComponents(year: 2030, month: 1, day: 1)))
        let ramadan = HolidayDate.otherCalendar(.islamic, month: 9, day: 1)
        #expect(ramadan.upcoming(3, from: start, calendar: calendar).map { calendar.component(.year, from: $0) } == [2030, 2030, 2031])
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

@MainActor
struct HolidayDetailsTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        return calendar
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
    }

    private func details(_ id: String, on now: Date) throws -> HolidayDetails {
        let holiday = try #require(HolidayStore.bundled.holidays.first { $0.id == id })
        return HolidayDetails(holiday: holiday, now: now, calendar: calendar)
    }

    @Test func countsDownAcrossTheClockChange() throws {
        #expect(try details("new-years-eve", on: date(2026, 12, 31, 23)).countdown == "Today")
        #expect(try details("new-years-eve", on: date(2026, 12, 30, 23)).countdown == "Tomorrow")
        #expect(try details("eiffel-tower-day", on: date(2027, 3, 1, 12)).countdown == "In 30 days")
    }

    @Test func aPassedHolidayShowsNextYear() throws {
        let details = try details("thanksgiving", on: date(2026, 12, 31))
        #expect(details.date == date(2027, 11, 25))
        #expect(details.year == 2027)
        #expect(details.rule == "Fourth Thursday of November")
    }

    @Test func leapDayOnlyLandsInLeapYears() throws {
        let details = try details("time-refund-day", on: date(2027, 3, 1))
        #expect([details.date] + details.later == [2028, 2032, 2036, 2040].map { date($0, 2, 29) })
    }

    @Test func listsTheOtherHolidays() throws {
        let details = try details("new-years-eve", on: date(2026, 12, 31))
        #expect(details.others.count >= 3)
        #expect(!details.others.contains { $0.id == "new-years-eve" })
    }

    @Test func movingDatesAreExplained() {
        #expect(HolidayDate.fixed(month: 1, day: 1).rule == nil)
        #expect(HolidayDate.weekday(month: 5, weekday: 2, ordinal: -1, offset: 0).rule == "Last Monday of May")
        #expect(
            HolidayDate.weekday(month: 11, weekday: 5, ordinal: 4, offset: 1).rule
                == "The day after the fourth Thursday of November"
        )
        #expect(HolidayDate.easter(offset: -47).rule == "47 days before Easter")
    }
}

struct MonthTabTests {
    private func names(_ month: Int, _ day: Int) async throws -> [String] {
        try await withDependencies {
            $0.date.now = try Date("2026-11-26T12:00:00Z", strategy: .iso8601)
            $0.timeZone = .gmt
        } operation: {
            try await HolidayClient.liveValue.getMonthsHolidays(month, day).map(\.name)
        }
    }

    @Test func passedDatesShowNextYear() async throws {
        #expect(try await names(2, 8).contains("Ramadan Begins"))
        #expect(try await !names(2, 18).contains("Ramadan Begins"))
        #expect(try await names(11, 25).contains("Thanksgiving"))
    }

    @Test func todayAndLaterShowThisYear() async throws {
        #expect(try await names(11, 26).contains("Thanksgiving"))
        #expect(try await names(12, 5).contains("Hanukkah Begins"))
    }
}
