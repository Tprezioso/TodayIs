//
//  ScrapbookTests.swift
//  TodayIsTests
//

import ComposableArchitecture
import Foundation
import Testing
@testable import TodayIs

private var newYork: Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "America/New_York")!
    return calendar
}

private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 12) -> Date {
    newYork.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
}

private func holiday(_ id: String) throws -> Holiday {
    try #require(HolidayStore.bundled.holidays.first { $0.id == id })
}

private func stamp(_ id: String, _ year: Int, _ month: Int, _ day: Int) -> Celebration {
    Celebration(holidayID: id, on: date(year, month, day), calendar: newYork)
}

@MainActor
struct ScrapbookTests {
    @Test func stampingAndUndoing() async throws {
        let state = NationalDayDomain.State(holiday: try holiday("new-years-eve"))
        // Another year's stamp must survive the undo.
        let lastYear = stamp("new-years-eve", 2025, 12, 31)
        state.$celebrations.withLock { $0 = [lastYear] }
        let store = TestStore(initialState: state) {
            NationalDayDomain()
        } withDependencies: {
            // Already January 1 in GMT.
            $0.date.now = date(2026, 12, 31, 23)
            $0.calendar = newYork
        }

        await store.send(.didTapStampButton) {
            $0.$celebrations.withLock { $0 = [lastYear, stamp("new-years-eve", 2026, 12, 31)] }
        }
        #expect(store.state.latestStamp?.dateText == "Dec 31, 2026")

        await store.send(.didTapStampButton) {
            $0.$celebrations.withLock { $0 = [lastYear] }
        }
    }

    @Test func pagesAreGroupedByMonthNewestFirst() {
        let state = ScrapbookFeature.State()
        state.$celebrations.withLock {
            $0 = [
                stamp("eiffel-tower-day", 2026, 3, 31),
                stamp("a-holiday-we-dropped", 2026, 12, 30),
                stamp("new-years-eve", 2026, 12, 31),
                stamp("hogmanay", 2026, 12, 31),
            ]
        }
        #expect(state.pages.map(\.title) == ["December 2026", "March 2026"])
        #expect(state.pages.first?.stamps.map(\.holiday.id) == ["hogmanay", "new-years-eve"])
    }

    @Test func removingAStamp() async {
        let state = ScrapbookFeature.State()
        let kept = stamp("hogmanay", 2026, 12, 31)
        let removed = stamp("new-years-eve", 2026, 12, 31)
        state.$celebrations.withLock { $0 = [kept, removed] }
        let store = TestStore(initialState: state) { ScrapbookFeature() }
        await store.send(.didRemoveStamp(removed.id)) {
            $0.$celebrations.withLock { $0 = [kept] }
        }
    }

    @Test func onlyTodaysHolidaysCanBeStamped() throws {
        let holiday = try holiday("new-years-eve")
        #expect(HolidayDetails(holiday: holiday, now: date(2026, 12, 31, 23), calendar: newYork).isToday)
        #expect(!HolidayDetails(holiday: holiday, now: date(2026, 12, 30, 23), calendar: newYork).isToday)
    }

    @Test func stampsSurviveSavingAndLoading() throws {
        let stamps = [stamp("new-years-eve", 2026, 12, 31)]
        #expect(try JSONDecoder().decode([Celebration].self, from: JSONEncoder().encode(stamps)) == stamps)
    }
}
