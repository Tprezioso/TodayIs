//
//  Celebration.swift
//  TodayIs
//

import ComposableArchitecture
import Foundation

/// A stamp in the scrapbook. Each holiday can be stamped once a year.
struct Celebration: Codable, Equatable, Identifiable, Sendable {
    var holidayID: Holiday.ID
    // Stored as a calendar day, so a stamp keeps its date in every time zone.
    var year: Int
    var month: Int
    var day: Int

    var id: String { "\(holidayID)-\(year)" }

    init(holidayID: Holiday.ID, on date: Date, calendar: Calendar) {
        self.holidayID = holidayID
        year = calendar.component(.year, from: date)
        month = calendar.component(.month, from: date)
        day = calendar.component(.day, from: date)
    }

    /// Such as "Dec 31, 2026". English, like the holidays.
    var dateText: String {
        "\(Self.english.shortMonthSymbols[month - 1]) \(day), \(year)"
    }

    var monthText: String {
        "\(Self.english.monthSymbols[month - 1]) \(year)"
    }

    private static let english: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "en_US")
        return calendar
    }()
}

extension SharedKey where Self == FileStorageKey<[Celebration]>.Default {
    /// Every stamp, oldest first.
    static var celebrations: Self {
        Self[.fileStorage(.documentsDirectory.appending(component: "celebrations.json")), default: []]
    }
}
