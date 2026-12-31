//
//  SyncTests.swift
//  TodayIsTests
//

import ComposableArchitecture
import Foundation
import Testing
@testable import TodayIs

private final class FakeCloud: CloudStore {
    var values: [String: Data] = [:]
    func data(forKey key: String) -> Data? { values[key] }
    func set(_ data: Data?, forKey key: String) { values[key] = data }
    func removeObject(forKey key: String) { values[key] = nil }
}

private func stamp(_ id: String, _ day: Int) -> Celebration {
    let date = Calendar.localGregorian.date(from: DateComponents(year: 2026, month: 12, day: day, hour: 12))!
    return Celebration(holidayID: id, on: date, calendar: .localGregorian)
}

/// One app, with its own storage.
@MainActor
private final class Device {
    @Shared var stamps: [Celebration]
    let sync: ScrapbookSync

    init(_ initial: [Celebration], cloud: FakeCloud) {
        let defaults = UserDefaults(suiteName: "SyncTests-\(UUID())")!
        (_stamps, sync) = withDependencies {
            $0.defaultFileStorage = .inMemory
        } operation: {
            let shared = Shared(.celebrations)
            shared.withLock { $0 = initial }
            return (shared, ScrapbookSync(cloud: cloud, defaults: defaults))
        }
    }

    func set(_ new: [Celebration], at time: Double) {
        $stamps.withLock { $0 = new }
        sync(at: time)
    }

    func sync(at time: Double) { sync.sync(now: Date(timeIntervalSince1970: time)) }
}

@MainActor
struct ScrapbookSyncTests {
    private let a = stamp("hogmanay", 30), b = stamp("new-years-eve", 31)

    @Test func aloneNothingChanges() {
        let phone = Device([a, b], cloud: FakeCloud())
        phone.sync(at: 1)
        #expect(phone.stamps == [a, b])
    }

    @Test func existingScrapbooksAreCombined() {
        let cloud = FakeCloud()
        let phone = Device([b], cloud: cloud), watch = Device([a], cloud: cloud)
        phone.sync(at: 1); watch.sync(at: 2); phone.sync(at: 3)
        #expect(phone.stamps == [a, b])
        #expect(watch.stamps == [a, b])
    }

    @Test func removingAndStampingAgainReachesTheOtherApp() {
        let cloud = FakeCloud()
        let phone = Device([a, b], cloud: cloud), watch = Device([], cloud: cloud)
        phone.sync(at: 1); watch.sync(at: 2)
        watch.set([a], at: 3); phone.sync(at: 4)
        #expect(phone.stamps == [a])
        phone.set([a, b], at: 5); watch.sync(at: 6)
        #expect(watch.stamps == [a, b])
    }

    @Test func anOldCopyCantUndoAChange() {
        let cloud = FakeCloud()
        let phone = Device([a, b], cloud: cloud), watch = Device([], cloud: cloud)
        phone.sync(at: 1); watch.sync(at: 2)
        let old = cloud.values
        phone.set([a], at: 3)
        // The watch was offline, and its copy replaces the phone's in iCloud.
        cloud.values = old
        phone.sync(at: 4); watch.sync(at: 5)
        #expect(phone.stamps == [a])
        #expect(watch.stamps == [a])
    }

    @Test func losingICloudKeepsTheStamps() {
        let cloud = FakeCloud()
        let phone = Device([a, b], cloud: cloud)
        phone.sync(at: 1)
        cloud.values = [:]
        phone.sync(at: 2)
        #expect(phone.stamps == [a, b])
    }

    @Test func aCopyWeCantReadIsLeftAlone() {
        let cloud = FakeCloud()
        cloud.values[CloudKey.scrapbook] = Data("newer".utf8)
        let phone = Device([a], cloud: cloud)
        phone.sync(at: 1)
        #expect(phone.stamps == [a])
        #expect(cloud.values[CloudKey.scrapbook] == Data("newer".utf8))
    }
}

@MainActor
struct PhoneReminderTests {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func makeStore(
        phone: PhoneReminder?,
        scheduled: LockIsolated<[Int]>,
        published: LockIsolated<[PhoneReminder?]> = LockIsolated([])
    ) -> TestStoreOf<ReminderFeature> {
        let note = LockIsolated(phone)
        let state = ReminderFeature.State()
        state.$isOn.withLock { $0 = true }
        return TestStore(initialState: state) {
            ReminderFeature()
        } withDependencies: {
            $0.defaultAppStorage = .inMemory
            $0.date.now = now
            $0.calendar = .localGregorian
            $0.reminderClient.replaceAll = { reminders in scheduled.withValue { $0.append(reminders.count) } }
            $0.phoneReminderClient.current = { note.value }
            $0.phoneReminderClient.forget = { note.setValue(nil) }
            $0.phoneReminderClient.publish = { reminder in published.withValue { $0.append(reminder) } }
        }
    }

    @Test func theWatchStaysQuietWhileTheIPhoneReminds() async {
        let phone = PhoneReminder(minuteOfDay: 480, through: now.addingTimeInterval(86_400))
        let scheduled = LockIsolated<[Int]>([])
        let store = makeStore(phone: phone, scheduled: scheduled)
        await store.send(.refresh) { $0.phoneReminder = phone }
        await store.finish()
        #expect(scheduled.value == [0])

        await store.send(.useThisDevice) { $0.phoneReminder = nil }
        await store.receive(\.toggled)
        await store.receive(\.permissionReceived)
        await store.finish()
        #expect(scheduled.value == [0, 60])
    }

    @Test func theWatchTakesOverWhenTheIPhoneRunsOut() async {
        let scheduled = LockIsolated<[Int]>([])
        let store = makeStore(
            phone: PhoneReminder(minuteOfDay: 480, through: now.addingTimeInterval(-1)), scheduled: scheduled
        )
        await store.send(.refresh)
        await store.finish()
        #expect(scheduled.value == [60])
    }

    @Test func theIPhoneTellsTheWatchWhenItStartsAndStops() async {
        let published = LockIsolated<[PhoneReminder?]>([])
        let store = makeStore(phone: nil, scheduled: LockIsolated([]), published: published)
        await store.send(.refresh)
        await store.finish()
        #expect(published.value.first??.minuteOfDay == 480)
        await store.send(.toggled(false)) { $0.$isOn.withLock { $0 = false } }
        await store.finish()
        #expect(published.value.count == 2)
        #expect(published.value.last == .some(nil))
    }
}
