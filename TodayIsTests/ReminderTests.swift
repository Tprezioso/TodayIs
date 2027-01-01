//
//  ReminderTests.swift
//  TodayIsTests
//

import ComposableArchitecture
import Foundation
import Testing
import UserNotifications
import UIKit
@testable import TodayIs

private var newYork: Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "America/New_York")!
    return calendar
}

private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
    newYork.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
}

struct HolidayReminderTests {
    private func upcoming(from now: Date, minuteOfDay: Int = 8 * 60) -> [HolidayReminder] {
        HolidayReminder.upcoming(from: now, minuteOfDay: minuteOfDay, calendar: newYork, store: .bundled)
    }

    @Test func startsTodayWhenTheTimeIsStillAhead() {
        let first = upcoming(from: date(2027, 2, 9, 7, 59)).first
        // Mardi Gras 2027 is on February 9, and moving holidays come first.
        #expect(first?.title.contains("Mardi Gras") == true)
        #expect(first?.date == DateComponents(year: 2027, month: 2, day: 9, hour: 8, minute: 0))
    }

    @Test func startsTomorrowOnceTheTimeHasPassed() {
        #expect(upcoming(from: date(2027, 2, 9, 8)).first?.date.day == 10)
    }

    @Test func staysUnderTheSystemLimitWithOneADay() {
        // Spans the year end and the March clock change.
        for now in [date(2027, 12, 20, 6), date(2028, 2, 1, 6)] {
            let reminders = upcoming(from: now, minuteOfDay: 2 * 60 + 30 + 6 * 60)
            #expect(reminders.count == 60)
            #expect(Set(reminders.map(\.id)).count == 60)
            #expect(reminders.allSatisfy { $0.date.hour == 8 && $0.date.minute == 30 })
        }
    }
}

@MainActor
struct ReminderFeatureTests {
    private func makeStore(
        isOn: Bool = false,
        isAllowed: Bool = true,
        scheduled: LockIsolated<[[HolidayReminder]]>
    ) -> TestStoreOf<ReminderFeature> {
        let state = ReminderFeature.State()
        state.$isOn.withLock { $0 = isOn }
        return TestStore(initialState: state) {
            ReminderFeature()
        } withDependencies: {
            $0.defaultAppStorage = .inMemory
            $0.date.now = date(2027, 2, 9, 7)
            $0.calendar = newYork
            $0.reminderClient.requestPermission = { isAllowed }
            $0.reminderClient.replaceAll = { reminders in scheduled.withValue { $0.append(reminders) } }
        }
    }

    @Test func turningOnSchedulesReminders() async {
        let scheduled = LockIsolated<[[HolidayReminder]]>([])
        let store = makeStore(scheduled: scheduled)
        await store.send(.toggled(true))
        await store.receive(\.permissionReceived) { $0.$isOn.withLock { $0 = true } }
        await store.finish()
        #expect(scheduled.value.map(\.count) == [60])
    }

    @Test func deniedPermissionLeavesItOff() async {
        let scheduled = LockIsolated<[[HolidayReminder]]>([])
        let store = makeStore(isAllowed: false, scheduled: scheduled)
        await store.send(.toggled(true))
        await store.receive(\.permissionReceived) { $0.isPermissionDenied = true }
        await store.finish()
        #expect(scheduled.value.isEmpty)
    }

    @Test func turningOffClearsReminders() async {
        let scheduled = LockIsolated<[[HolidayReminder]]>([])
        let store = makeStore(isOn: true, scheduled: scheduled)
        await store.send(.toggled(false)) { $0.$isOn.withLock { $0 = false } }
        await store.finish()
        #expect(scheduled.value == [[]])
    }

    @Test func changingTheTimeReschedules() async {
        let scheduled = LockIsolated<[[HolidayReminder]]>([])
        let store = makeStore(isOn: true, scheduled: scheduled)
        await store.send(.timeChanged(minuteOfDay: 9 * 60 + 15)) { $0.$minuteOfDay.withLock { $0 = 9 * 60 + 15 } }
        await store.finish()
        #expect(scheduled.value.last?.first?.date.hour == 9)
        #expect(scheduled.value.last?.first?.date.minute == 15)
    }

    @Test func openingTheAppOnlySchedulesWhenOn() async {
        let scheduled = LockIsolated<[[HolidayReminder]]>([])
        let store = makeStore(scheduled: scheduled)
        await store.send(.refresh)
        await store.finish()
        #expect(scheduled.value == [[]])
    }
}

@MainActor
struct ShareCardTests {
    @Test(arguments: ShareCardStyle.allCases)
    func rendersAtFullSize(style: ShareCardStyle) throws {
        let image = try #require(ShareCard(holiday: Holiday.samples[0], date: .now, style: style).image())
        #expect(image.cgImage?.width == 1080)
        #expect(image.cgImage?.height == 1350)
    }

    @Test func showsTheDateInWords() throws {
        let holiday = try #require(HolidayStore.bundled.holidays.first { $0.id == "new-years-eve" })
        let date = try #require(Calendar.localGregorian.date(from: DateComponents(year: 2027, month: 12, day: 31)))
        #expect(ShareCard(holiday: holiday, date: date).dateText == "December 31")
    }

    @Test func solemnDaysHaveNoConfetti() throws {
        let holiday = try #require(HolidayStore.bundled.holidays.first { $0.id == "memorial-day" })
        #expect(ShareCardStyle.available(for: holiday) == [.classic, .poster, .minimal, .postcard, .chalkboard])
        #expect(ShareCardStyle.available(for: Holiday.samples[0]) == ShareCardStyle.allCases)
    }
}

@MainActor
struct ShowTodayTests {
    @Test func opensTodaysListFromAnywhere() {
        var state = TabBarFeature.State()
        state.selectedTab = .monthly
        state.isReminderPresented = true
        state.todayViewTab.nationalDayDetailState = .init(holiday: Holiday.samples[0])
        let store = Store(initialState: state) { TabBarFeature() }
        store.send(.showToday)
        #expect(store.selectedTab == .today)
        #expect(!store.isReminderPresented)
        #expect(store.todayViewTab.nationalDayDetailState == nil)
    }
}

@MainActor
struct ReminderTapTests {
    /// iOS calls these on the main thread and stops the app if the answer comes from another one.
    @Test func answersIOSOnTheMainThread() async throws {
        let delegate: any UNUserNotificationCenterDelegate = ReminderTapDelegate.shared
        let center = UNUserNotificationCenter.current()
        // These have no public initializer.
        let response = try #require((UNNotificationResponse.self as NSObject.Type).init() as? UNNotificationResponse)
        let notification = try #require((UNNotification.self as NSObject.Type).init() as? UNNotification)

        for _ in 1...20 {
            let tapWasOnMain = await withCheckedContinuation { continuation in
                delegate.userNotificationCenter?(center, didReceive: response) {
                    continuation.resume(returning: Thread.isMainThread)
                }
            }
            #expect(tapWasOnMain)

            let bannerWasOnMain = await withCheckedContinuation { continuation in
                delegate.userNotificationCenter?(center, willPresent: notification) { _ in
                    continuation.resume(returning: Thread.isMainThread)
                }
            }
            #expect(bannerWasOnMain)
        }
    }
}

struct ReminderSchedulerTests {
    /// Like the real one, adding a request with a known ID replaces it.
    private final class FakeCenter: ReminderCenter {
        var pending: [String: DateComponents] = [:]
        var delivered = ["holiday-2027-2-8"]

        func removeAllPendingNotificationRequests() { pending = [:] }
        func removeAllDeliveredNotifications() { delivered = [] }
        func add(_ request: UNNotificationRequest, withCompletionHandler: (@Sendable ((any Error)?) -> Void)?) {
            pending[request.identifier] = (request.trigger as? UNCalendarNotificationTrigger)?.dateComponents
        }
    }

    private func reminders(hour: Int) -> [HolidayReminder] {
        HolidayReminder.upcoming(from: date(2027, 2, 9, 5), minuteOfDay: hour * 60, calendar: newYork, store: .bundled)
    }

    @Test func aNewTimeReplacesTheOldOneAndClearsDelivered() {
        let center = FakeCenter()
        let scheduler = ReminderScheduler(center: center)
        scheduler.replaceAll(reminders(hour: 8))
        scheduler.replaceAll(reminders(hour: 9))
        #expect(center.pending.count == 60)
        #expect(center.pending.values.allSatisfy { $0.hour == 9 })
        #expect(center.delivered.isEmpty)
    }

    @Test func turningOffLeavesNothing() {
        let center = FakeCenter()
        let scheduler = ReminderScheduler(center: center)
        scheduler.replaceAll(reminders(hour: 8))
        scheduler.replaceAll([])
        #expect(center.pending.isEmpty)
    }

    /// Spinning the time picker starts many changes, each cancelling the one before.
    @Test func quickChangesEndOnTheLastTime() async {
        for _ in 1...20 {
            let center = FakeCenter()
            let scheduler = ReminderScheduler(center: center)
            var tasks: [Task<Void, Never>] = []
            for hour in 6...20 {
                let batch = reminders(hour: hour)
                tasks.last?.cancel()
                tasks.append(Task.detached { scheduler.replaceAll(batch) })
            }
            for task in tasks { await task.value }
            #expect(center.pending.count == 60)
            #expect(center.pending.values.allSatisfy { $0.hour == 20 })
        }
    }
}
