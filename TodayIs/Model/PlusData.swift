//
//  PlusData.swift
//  TodayIs
//

import Foundation

/// A holiday someone made up themselves, on the same date every year.
struct CustomHoliday: Codable, Equatable, Identifiable, Sendable {
    static let idPrefix = "custom-"

    var id: String = idPrefix + UUID().uuidString
    var name = ""
    var emoji = "🎉"
    var note = ""
    var celebration = ""
    var month = 1
    var day = 1
    /// Removed ones are kept, so another device can't bring them back and old stamps still show.
    var isRemoved = false
    var changedAt = Date.distantPast

    var holiday: Holiday {
        Holiday(
            id: id,
            name: name,
            emoji: emoji,
            description: note.isEmpty ? "A holiday all your own." : note,
            celebration: celebration.isEmpty ? "Any way you like. You made the rules!" : celebration,
            date: .fixed(month: month, day: day)
        )
    }
}

/// What someone asked for on one holiday.
struct HolidayPin: Codable, Equatable, Sendable {
    var isCountdown = false
    /// How many days ahead to send a heads-up. Nil means none.
    var daysBefore: Int?
    var changedAt = Date.distantPast
}

/// Everything people add themselves. The iPhone, iPad and watch apps keep it the same through iCloud.
struct PlusData: Codable, Equatable, Sendable {
    var customs: [CustomHoliday.ID: CustomHoliday] = [:]
    var pins: [Holiday.ID: HolidayPin] = [:]

    /// In calendar order.
    var activeCustoms: [CustomHoliday] {
        customs.values.filter { !$0.isRemoved }.sorted { ($0.month, $0.day, $0.name) < ($1.month, $1.day, $1.name) }
    }

    /// The latest change to each item wins.
    mutating func merge(_ other: PlusData) {
        customs.merge(other.customs) { $0.changedAt >= $1.changedAt ? $0 : $1 }
        pins.merge(other.pins) { $0.changedAt >= $1.changedAt ? $0 : $1 }
    }

    /// The holidays being counted down to, soonest first.
    func countdowns(from now: Date, calendar: Calendar, store: HolidayStore) -> [(holiday: Holiday, date: Date)] {
        store.holidays
            .filter { pins[$0.id]?.isCountdown == true }
            .compactMap { holiday in
                holiday.date.upcoming(1, from: now, calendar: calendar).first.map { (holiday, $0) }
            }
            .sorted { ($0.date, $0.holiday.name) < ($1.date, $1.holiday.name) }
    }
}

/// Saves to a file the widgets can read too.
final class PlusStorage: @unchecked Sendable {
    static let didChange = Notification.Name("PlusStorageDidChange")
    static let shared = PlusStorage(directory: defaultDirectory)

    private struct Contents: Codable {
        var isOwned = false
        var data = PlusData()
    }

    private let file: URL
    private let lock = NSLock()

    init(directory: URL) {
        file = directory.appending(component: "plus.json")
    }

    private static var defaultDirectory: URL {
        // Tests get an empty folder of their own.
        if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil {
            let folder = URL.temporaryDirectory.appending(component: UUID().uuidString)
            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            return folder
        }
        return FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: "group.com.Swifttom.TodayIs")
            ?? .documentsDirectory
    }

    var data: PlusData { lock.withLock { read().data } }
    /// Whether Today Is Plus has been bought, as of the last check.
    var isOwned: Bool { lock.withLock { read().isOwned } }

    func update(_ change: (inout PlusData) -> Void) { write { change(&$0.data) } }
    func setOwned(_ isOwned: Bool) { write { $0.isOwned = isOwned } }

    private func read() -> Contents {
        (try? Data(contentsOf: file)).flatMap { try? JSONDecoder().decode(Contents.self, from: $0) } ?? Contents()
    }

    private func write(_ change: (inout Contents) -> Void) {
        let hasChanged = lock.withLock {
            let old = read()
            var new = old
            change(&new)
            guard new.isOwned != old.isOwned || new.data != old.data else { return false }
            try? JSONEncoder().encode(new).write(to: file, options: .atomic)
            return true
        }
        if hasChanged { NotificationCenter.default.post(name: Self.didChange, object: self) }
    }
}

extension Holiday {
    var isCustom: Bool { id.hasPrefix(CustomHoliday.idPrefix) }
}

extension HolidayStore {
    /// The bundled holidays, with people's own ones first.
    static var current: HolidayStore { with(PlusStorage.shared.data) }

    static func with(_ data: PlusData) -> HolidayStore {
        let customs = data.activeCustoms.map(\.holiday)
        return customs.isEmpty ? bundled : HolidayStore(holidays: customs + bundled.holidays)
    }
}
