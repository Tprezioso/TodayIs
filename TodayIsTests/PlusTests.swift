//
//  PlusTests.swift
//  TodayIsTests
//

import ComposableArchitecture
import Foundation
import StoreKitTest
import Testing
import XCTest
@testable import TodayIs

private var newYork: Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "America/New_York")!
    return calendar
}

private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 12) -> Date {
    newYork.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
}

private func makeStorage() -> PlusStorage {
    let folder = URL.temporaryDirectory.appending(component: UUID().uuidString)
    try! FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    return PlusStorage(directory: folder)
}

private func client(_ storage: PlusStorage) -> PlusClient {
    var client = PlusClient.testValue
    client.isOwned = { storage.isOwned }
    client.data = { storage.data }
    client.update = { storage.update($0) }
    return client
}

private let chili = CustomHoliday(id: "custom-chili", name: "Dad's Chili Day", emoji: "🌶️", month: 12, day: 31, changedAt: date(2026, 1, 1))

private final class FakeCloud: CloudStore {
    var values: [String: Data] = [:]
    func data(forKey key: String) -> Data? { values[key] }
    func set(_ data: Data?, forKey key: String) { values[key] = data }
    func removeObject(forKey key: String) { values[key] = nil }
}

@MainActor
struct CustomHolidayTests {
    private func makeStore(_ storage: PlusStorage) -> TestStoreOf<CustomHolidaysFeature> {
        let store = TestStore(initialState: CustomHolidaysFeature.State()) {
            CustomHolidaysFeature()
        } withDependencies: {
            $0.plusClient = client(storage)
            $0.date.now = date(2026, 12, 31, 23)
            $0.calendar = newYork
            $0.uuid = .incrementing
        }
        store.exhaustivity = .off
        return store
    }

    @Test func theFirstIsFreeAndTheSecondNeedsPlus() async throws {
        let storage = makeStorage(), store = makeStore(storage)
        await store.send(.addTapped)
        // Today where the person is, though it's already January in GMT.
        #expect(store.state.draft?.month == 12 && store.state.draft?.day == 31)
        var draft = try #require(store.state.draft)
        draft.name = "  Dad's Chili Day "
        await store.send(.draftChanged(draft))
        await store.send(.saveTapped)
        #expect(store.state.holidays.map(\.name) == ["Dad's Chili Day"])

        await store.send(.addTapped)
        #expect(store.state.isPlusPresented && store.state.draft == nil)

        storage.setOwned(true)
        await store.send(.addTapped)
        #expect(store.state.draft != nil)
    }

    @Test func aBlankNameCantBeSaved() async {
        let storage = makeStorage(), store = makeStore(storage)
        await store.send(.addTapped)
        await store.send(.saveTapped)
        #expect(storage.data.customs.isEmpty)
    }

    @Test func ownHolidaysComeFirstOnTheirDay() {
        let store = HolidayStore.with(PlusData(customs: [chili.id: chili]))
        let names = store.holidays(month: 12, day: 31, year: 2026).map(\.name)
        #expect(names.first == "Dad's Chili Day")
        #expect(names.contains("New Year's Eve"))
    }

    @Test func removingAlsoDropsItsCountdown() async {
        let storage = makeStorage(), store = makeStore(storage)
        storage.update {
            $0.customs[chili.id] = chili
            $0.pins[chili.id] = HolidayPin(isCountdown: true, daysBefore: 1)
        }
        await store.send(.removed(chili.id))
        #expect(storage.data.activeCustoms.isEmpty)
        #expect(storage.data.pins[chili.id]?.isCountdown == false)
        #expect(storage.data.pins[chili.id]?.daysBefore == nil)
    }

    @Test(arguments: [("a", false), ("5", false), ("#", false), ("🎂", true), ("❤️", true), ("👨‍👩‍👧", true), ("5️⃣", true)])
    func spotsEmoji(text: String, isEmoji: Bool) {
        #expect(Character(text).isEmoji == isEmoji)
    }
}

@MainActor
struct PinTests {
    private func makeStore(_ storage: PlusStorage, isAllowed: Bool = true) -> TestStoreOf<PinFeature> {
        let store = TestStore(initialState: PinFeature.State(holidayID: "halloween")) {
            PinFeature()
        } withDependencies: {
            $0.plusClient = client(storage)
            $0.date.now = date(2026, 10, 1)
            $0.reminderClient.requestPermission = { isAllowed }
        }
        store.exhaustivity = .off
        return store
    }

    @Test func pinsNeedPlus() async {
        let storage = makeStorage(), store = makeStore(storage)
        await store.send(.countdownTapped)
        #expect(store.state.isPlusPresented)
        await store.send(.plusPresented(false))
        await store.send(.headsUpPicked(daysBefore: 1))
        #expect(store.state.isPlusPresented)
        #expect(storage.data.pins.isEmpty)
    }

    @Test func pinsAreSaved() async {
        let storage = makeStorage(), store = makeStore(storage)
        storage.setOwned(true)
        await store.send(.countdownTapped)
        await store.send(.headsUpPicked(daysBefore: 3))
        await store.receive(\.permissionReceived)
        #expect(storage.data.pins["halloween"]?.isCountdown == true)
        #expect(storage.data.pins["halloween"]?.daysBefore == 3)
    }

    @Test func noPermissionMeansNoHeadsUp() async {
        let storage = makeStorage(), store = makeStore(storage, isAllowed: false)
        storage.setOwned(true)
        await store.send(.headsUpPicked(daysBefore: 3))
        await store.receive(\.permissionReceived)
        #expect(store.state.isPermissionDenied)
        #expect(storage.data.pins["halloween"]?.daysBefore == nil)
    }
}

struct HeadsUpTests {
    private func headsUps(_ days: Int, now: Date) -> [HolidayReminder] {
        HolidayReminder.headsUps(
            from: now, minuteOfDay: 480, pins: [chili.id: HolidayPin(daysBefore: days)],
            calendar: newYork, store: .with(PlusData(customs: [chili.id: chili]))
        )
    }

    @Test func comesAheadOfTime() {
        let first = headsUps(3, now: date(2026, 12, 1)).first
        #expect(first?.title == "🌶️ In 3 days: Dad's Chili Day")
        #expect(first?.date == DateComponents(year: 2026, month: 12, day: 28, hour: 8, minute: 0))
    }

    @Test func aMissedOneWaitsForNextYear() {
        #expect(headsUps(3, now: date(2026, 12, 29)).first?.date.year == 2027)
    }

    @Test @MainActor func dailyAndHeadsUpsStayUnderTheSystemLimit() async {
        let ids = HolidayStore.bundled.holidays.prefix(40).map(\.id)
        let pins = Dictionary(uniqueKeysWithValues: ids.map { ($0, HolidayPin(daysBefore: 1)) })
        let scheduled = LockIsolated<[HolidayReminder]>([])
        let state = ReminderFeature.State()
        state.$isOn.withLock { $0 = true }
        let store = TestStore(initialState: state) { ReminderFeature() } withDependencies: {
            $0.defaultAppStorage = .inMemory
            $0.date.now = date(2026, 12, 1)
            $0.calendar = newYork
            $0.plusClient.data = { PlusData(pins: pins) }
            $0.reminderClient.replaceAll = { scheduled.setValue($0) }
        }
        await store.send(.refresh)
        await store.finish()
        #expect(scheduled.value.count == 60)
        #expect(scheduled.value.filter { $0.id.hasPrefix("headsup-") }.count == 20)

        // Turning the daily one off keeps the heads-ups.
        await store.send(.toggled(false)) { $0.$isOn.withLock { $0 = false } }
        await store.finish()
        #expect(scheduled.value.count == 20)
    }
}

struct CountdownTests {
    private let data = PlusData(
        customs: [chili.id: chili],
        pins: [chili.id: HolidayPin(isCountdown: true), "halloween": HolidayPin(isCountdown: true), "hogmanay": HolidayPin()]
    )

    @Test func soonestFirstWithTheDaysLeft() {
        let entry = CountdownDays.list(data, now: date(2026, 10, 30, 23), calendar: newYork)
        #expect(entry == ["Halloween 1", "Dad's Chili Day 62"])
    }

    @Test func theDayItselfIsZero() {
        #expect(CountdownDays.list(data, now: date(2026, 12, 31, 23), calendar: newYork).first == "Dad's Chili Day 0")
    }
}

private enum CountdownDays {
    static func list(_ data: PlusData, now: Date, calendar: Calendar) -> [String] {
        data.countdowns(from: now, calendar: calendar, store: .with(data)).map {
            "\($0.holiday.name) \(calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: $0.date).day!)"
        }
    }
}

@MainActor
struct PlusSyncTests {
    @Test func holidaysReachTheOtherDeviceAndStayRemoved() {
        let cloud = FakeCloud(), a = makeStorage(), b = makeStorage()
        let phone = PlusSync(cloud: cloud, storage: a), other = PlusSync(cloud: cloud, storage: b)
        a.update { $0.customs[chili.id] = chili }
        phone.sync(); other.sync()
        #expect(b.data.activeCustoms == [chili])

        let old = cloud.values
        b.update {
            $0.customs[chili.id]?.isRemoved = true
            $0.customs[chili.id]?.changedAt = date(2026, 2, 1)
        }
        other.sync()
        cloud.values = old
        other.sync(); phone.sync()
        #expect(a.data.activeCustoms.isEmpty)
    }

    @Test func aDeviceWithoutPlusDoesntClearIt() {
        let cloud = FakeCloud(), a = makeStorage(), b = makeStorage()
        let buyer = PlusSync(cloud: cloud, storage: a), other = PlusSync(cloud: cloud, storage: b)
        buyer.setOwned(true)
        other.setOwned(false)
        #expect(cloud.values[CloudKey.plusOwned] != nil)
        buyer.setOwned(false) // Refunded
        #expect(cloud.values[CloudKey.plusOwned] == nil)
    }
}

@MainActor
struct PlusScreenTests {
    @Test func buyingUnlocks() async {
        let store = TestStore(initialState: PlusFeature.State()) { PlusFeature() } withDependencies: {
            $0.plusClient.purchase = { .bought }
        }
        await store.send(.task)
        await store.receive(\.priceLoaded) { $0.price = "$4.99" }
        await store.send(.buyTapped) { $0.isWorking = true }
        await store.receive(\.purchaseFinished) { $0.isWorking = false; $0.isOwned = true }
    }

    @Test func cancellingSaysNothingAndFailingExplains() async {
        let store = TestStore(initialState: PlusFeature.State()) { PlusFeature() }
        await store.send(.buyTapped) { $0.isWorking = true }
        await store.receive(\.purchaseFinished) { $0.isWorking = false }
        store.dependencies.plusClient.purchase = { throw CancellationError() }
        await store.send(.buyTapped) { $0.isWorking = true }
        await store.receive(\.purchaseFinished) {
            $0.isWorking = false
            $0.message = "The purchase didn't go through. You haven't been charged."
        }
    }
}

@MainActor
struct TipTests {
    @Test func tippingSaysThanks() async {
        let store = TestStore(initialState: TipFeature.State()) { TipFeature() } withDependencies: {
            $0.tipClient.give = { _ in .bought }
        }
        await store.send(.task)
        await store.receive(\.pricesLoaded) { $0.prices = [.small: "$1.99", .medium: "$4.99", .large: "$9.99"] }
        await store.send(.tipTapped(.medium)) { $0.giving = .medium }
        await store.receive(\.finished) { $0.giving = nil; $0.thanks = .medium }
    }

    @Test func cancellingSaysNothingAndFailingExplains() async {
        let store = TestStore(initialState: TipFeature.State()) { TipFeature() }
        await store.send(.tipTapped(.small)) { $0.giving = .small }
        await store.receive(\.finished) { $0.giving = nil }
        store.dependencies.tipClient.give = { _ in throw CancellationError() }
        await store.send(.tipTapped(.small)) { $0.giving = .small }
        await store.receive(\.finished) {
            $0.giving = nil
            $0.message = "The tip didn't go through. You haven't been charged."
        }
    }
}

@MainActor
struct AppIconTests {
    @Test func everyChoiceIsInTheApp() throws {
        let icons = try #require(Bundle.main.object(forInfoDictionaryKey: "CFBundleIcons") as? [String: Any])
        let alternates = try #require(icons["CFBundleAlternateIcons"] as? [String: Any])
        #expect(Set(alternates.keys) == Set(AppIconChoice.allCases.compactMap(\.alternateName)))
        for icon in AppIconChoice.allCases {
            #expect(UIImage(named: icon.previewName) != nil, "\(icon.name) has no preview")
        }
    }
}

/// Uses Apple's local test store, so nothing is really bought. It passes, but `xcodebuild` (27)
/// doesn't exit after a test opens an `SKTestSession`, so it only runs when asked for:
/// `TEST_RUNNER_STOREKIT_TESTS=1 xcodebuild test -only-testing:TodayIsTests/StoreKitTests ...`
final class StoreKitTests: XCTestCase {
    @MainActor
    func testBuyRestoreAndRefund() async throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["STOREKIT_TESTS"] != nil)
        let file = URL(filePath: #filePath).deletingLastPathComponent()
            .appending(path: "../TodayIs/Plus.storekit").standardized
        let session = try SKTestSession(contentsOf: file)
        session.resetToDefaultState()
        session.disableDialogs = true
        session.clearTransactions()
        defer { session.clearTransactions() }

        let ownedAtFirst = await PlusPurchases.refresh()
        XCTAssertFalse(ownedAtFirst)
        // Tips can be given again and again, and don't unlock Plus.
        let prices = try await TipClient.liveValue.prices()
        XCTAssertEqual(prices.count, Tip.allCases.count)
        for tip in [Tip.small, .small, .medium, .large] {
            let given = try await TipClient.liveValue.give(tip)
            XCTAssertEqual(given, .bought)
        }
        let ownedAfterTipping = await PlusPurchases.refresh()
        XCTAssertFalse(ownedAfterTipping)

        let price = try await PlusPurchases.product().displayPrice
        XCTAssert(price.contains("4.99"))
        let result = try await PlusPurchases.purchase()
        XCTAssertEqual(result, .bought)
        XCTAssert(PlusStorage.shared.isOwned)
        let ownedAfterBuying = await PlusPurchases.refresh()
        XCTAssert(ownedAfterBuying)

        let transaction = try XCTUnwrap(session.allTransactions().first { $0.productIdentifier == PlusPurchases.productID })
        try session.refundTransaction(identifier: transaction.identifier)
        for _ in 0..<20 {
            guard await PlusPurchases.refresh() else { break }
            try await Task.sleep(for: .milliseconds(200))
        }
        XCTAssertFalse(PlusStorage.shared.isOwned)
    }
}
