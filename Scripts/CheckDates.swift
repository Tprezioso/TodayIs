//
//  CheckDates.swift
//  Run with Scripts/check-dates.sh. Not part of the app.
//

import Foundation

/// Apple's name for a holiday, when it differs from ours.
let ourNames = [
    "Daylight Saving Time": "Daylight Saving Time Begins",
    "Daylight Saving Time End": "Daylight Saving Time Ends",
    "Kwanzaa": "Kwanzaa Begins",
    "Hanukkah (1st day)": "Hanukkah Begins",
    "Passover": "Passover Begins",
    "First Night of Ramadan": "Ramadan Begins",
]

/// Differences that have been looked into. Keyed by our name, with a year if it's only that year.
let explained = [
    "Passover Begins": "Apple shows the evening before; we show the first full day",
    "Ramadan Begins": "Apple usually shows the evening before; we show the first day of fasting",
    "Eid al-Fitr": "depends on the moon",
    "Eid al-Adha": "depends on the moon",
    "Ashura": "depends on the moon",
    "Tax Day": "Apple leaves out Washington's Emancipation Day",
    "Lunar New Year 2027": "Apple's own China and Hong Kong calendars say February 6, like we do",
]

struct Event {
    var name: String
    var dates: [String]
}

@main
struct CheckDates {
    static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar
    }()

    static func main() throws {
        let ics = try String(contentsOfFile: CommandLine.arguments[1], encoding: .utf8)
        let data = try Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[2]))
        let holidays = try JSONDecoder().decode([Holiday].self, from: data)
        let ours = Dictionary(holidays.map { (key($0.name), $0) }, uniquingKeysWith: { first, _ in first })
        let thisYear = calendar.component(.year, from: Date())

        var apple: [String: Set<String>] = [:]
        for event in events(in: ics) { apple[event.name, default: []].formUnion(event.dates) }
        guard !apple.isEmpty else {
            print("Could not read any holidays from Apple's calendar.")
            exit(1)
        }

        var matches = 0, notes: [String] = [], problems: [String] = [], missing: [String] = []
        for (appleName, dates) in apple.sorted(by: { $0.key < $1.key }) where !appleName.contains("(observed)") && !appleName.contains("(day 2)") {
            guard let holiday = ours[key(ourNames[appleName] ?? appleName)] else {
                missing.append(appleName)
                continue
            }
            for date in dates.sorted() {
                let year = Int(date.prefix(4))!
                guard year >= thisYear else { continue }
                let mine = holiday.date.days(in: year).map { String(format: "%04d-%02d-%02d", year, $0.month, $0.day) }
                if mine.contains(date) {
                    matches += 1
                } else {
                    let line = "\(holiday.name) \(year): Apple \(date), ours \(mine.isEmpty ? "none" : mine.joined(separator: ", "))"
                    // An explanation only covers a small shift, not a date that is plainly wrong.
                    if let reason = explained["\(holiday.name) \(year)"] ?? explained[holiday.name], isClose(date, mine) {
                        notes.append("\(line) (\(reason))")
                    } else {
                        problems.append(line)
                    }
                }
            }
        }

        for holiday in holidays {
            if case let .listed(dates, _) = holiday.date, let last = dates.max(), Int(last.prefix(4))! < thisYear + 2 {
                problems.append("\(holiday.name): the list of dates runs out after \(last). Look up more and add them.")
            }
        }

        print("\(matches) dates match Apple's calendar.")
        show("Already explained", notes)
        show("In Apple's calendar but not in the app", missing)
        show("NEEDS A LOOK", problems)
        exit(problems.isEmpty && missing.isEmpty ? 0 : 1)
    }

    static func show(_ title: String, _ lines: [String]) {
        guard !lines.isEmpty else { return }
        print("\n\(title):")
        lines.forEach { print("  \($0)") }
    }

    static func key(_ name: String) -> String {
        name.lowercased().filter { $0.isLetter || $0.isNumber }
    }

    static func isClose(_ date: String, _ others: [String]) -> Bool {
        guard let date = parse(date) else { return false }
        return others.compactMap(parse).contains { abs($0.timeIntervalSince(date)) <= 86_400 }
    }

    static func parse(_ text: String) -> Date? {
        let digits = text.filter(\.isNumber)
        guard digits.count >= 8, let number = Int(digits.prefix(8)) else { return nil }
        return calendar.date(from: DateComponents(year: number / 10_000, month: number / 100 % 100, day: number % 100))
    }

    static func events(in ics: String) -> [Event] {
        // Long lines are folded onto the next one, which starts with a space.
        let text = ics.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\n ", with: "")
        return text.components(separatedBy: "BEGIN:VEVENT").dropFirst().compactMap { block in
            func value(_ name: String) -> String? {
                for line in block.split(separator: "\n") where line.hasPrefix(name + ":") || line.hasPrefix(name + ";") {
                    return line.firstIndex(of: ":").map { String(line[line.index(after: $0)...]) }
                }
                return nil
            }
            guard let name = value("SUMMARY"), let start = value("DTSTART").flatMap(parse) else { return nil }
            let year = calendar.component(.year, from: start)
            let first = HolidayDate.fixed(
                month: calendar.component(.month, from: start),
                day: calendar.component(.day, from: start)
            )
            var date = first
            var count = 1
            if let rule = value("RRULE") {
                var parts: [String: String] = [:]
                for part in rule.split(separator: ";") {
                    let pair = part.split(separator: "=")
                    if pair.count == 2 { parts[String(pair[0])] = String(pair[1]) }
                }
                count = parts["COUNT"].flatMap { Int($0) } ?? 5
                if let day = parts["BYDAY"], let month = parts["BYMONTH"].flatMap({ Int($0) }),
                   let weekday = ["SU", "MO", "TU", "WE", "TH", "FR", "SA"].firstIndex(of: String(day.suffix(2))),
                   let ordinal = Int(day.dropLast(2)) {
                    date = .weekday(month: month, weekday: weekday + 1, ordinal: ordinal, offset: 0)
                }
            }
            let dates = (year..<(year + count)).flatMap { year in
                date.days(in: year).map { String(format: "%04d-%02d-%02d", year, $0.month, $0.day) }
            }
            return Event(name: name.replacingOccurrences(of: "\\,", with: ","), dates: dates)
        }
    }
}
