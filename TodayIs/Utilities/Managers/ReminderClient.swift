//
//  ReminderClient.swift
//  TodayIs
//

import Dependencies
import Foundation
import UserNotifications

/// One morning notification.
struct HolidayReminder: Equatable, Sendable {
    var id: String
    var title: String
    var body: String
    var date: DateComponents

    /// iOS keeps at most 64 pending notifications per app. Opening the app tops them up again.
    static let daysToSchedule = 60

    /// A reminder for each upcoming day, starting today if the time hasn't passed yet.
    static func upcoming(
        from now: Date,
        minuteOfDay: Int,
        days: Int = daysToSchedule,
        calendar: Calendar,
        store: HolidayStore
    ) -> [HolidayReminder] {
        let today = calendar.startOfDay(for: now)
        let nowParts = calendar.dateComponents([.hour, .minute], from: now)
        let currentMinute = nowParts.hour! * 60 + nowParts.minute!
        let firstDay = currentMinute < minuteOfDay ? 0 : 1

        return (firstDay..<(firstDay + days)).compactMap { offset in
            guard
                let day = calendar.date(byAdding: .day, value: offset, to: today),
                let holiday = store.holidays(on: day, timeZone: calendar.timeZone).first
            else { return nil }
            var date = calendar.dateComponents([.year, .month, .day], from: day)
            date.hour = minuteOfDay / 60
            date.minute = minuteOfDay % 60
            return HolidayReminder(
                id: "holiday-\(date.year!)-\(date.month!)-\(date.day!)",
                title: "\(holiday.emoji) \(holiday.name)",
                body: holiday.description,
                date: date
            )
        }
    }

    /// Leaves room for the daily reminders.
    static let mostHeadsUps = 20

    /// The next heads-up for each holiday someone asked about, soonest first.
    static func headsUps(
        from now: Date,
        minuteOfDay: Int,
        pins: [Holiday.ID: HolidayPin],
        calendar: Calendar,
        store: HolidayStore
    ) -> [HolidayReminder] {
        store.holidays.compactMap { holiday -> (Date, HolidayReminder)? in
            guard let daysBefore = pins[holiday.id]?.daysBefore else { return nil }
            // This year's may have passed already, even though the holiday hasn't.
            for day in holiday.date.upcoming(2, from: now, calendar: calendar) {
                guard
                    let early = calendar.date(byAdding: .day, value: -daysBefore, to: day),
                    let time = calendar.date(
                        bySettingHour: minuteOfDay / 60, minute: minuteOfDay % 60, second: 0, of: early
                    ),
                    time > now
                else { continue }
                let when = daysBefore == 1 ? "Tomorrow" : daysBefore == 7 ? "In a week" : "In \(daysBefore) days"
                return (time, HolidayReminder(
                    id: "headsup-\(holiday.id)",
                    title: "\(holiday.emoji) \(when): \(holiday.name)",
                    body: holiday.celebration,
                    date: calendar.dateComponents([.year, .month, .day, .hour, .minute], from: time)
                ))
            }
            return nil
        }
        .sorted { $0.0 < $1.0 }
        .prefix(mostHeadsUps)
        .map(\.1)
    }
}

struct ReminderClient: Sendable {
    /// Asks for permission if needed, and returns whether notifications are allowed.
    var requestPermission: @Sendable () async -> Bool
    /// Replaces every scheduled reminder. An empty list turns them off.
    var replaceAll: @Sendable (_ reminders: [HolidayReminder]) async -> Void
    /// Emits when someone opens the app from a reminder.
    var taps: @Sendable () -> AsyncStream<Void>
}

extension ReminderClient: DependencyKey {
    static let liveValue: ReminderClient = ReminderClient(
        requestPermission: {
            (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
        },
        replaceAll: { ReminderScheduler.shared.replaceAll($0) },
        taps: { ReminderTapDelegate.shared.stream }
    )

    static let testValue: ReminderClient = ReminderClient(
        requestPermission: { true },
        replaceAll: { _ in },
        taps: { AsyncStream { $0.finish() } }
    )
    static let previewValue: ReminderClient = testValue
}

extension DependencyValues {
    var reminderClient: ReminderClient {
        get { self[ReminderClient.self] }
        set { self[ReminderClient.self] = newValue }
    }
}

/// The parts of the notification center the scheduler uses, so tests can stand in for it.
protocol ReminderCenter {
    func removeAllPendingNotificationRequests()
    func removeAllDeliveredNotifications()
    func add(_ request: UNNotificationRequest, withCompletionHandler: (@Sendable ((any Error)?) -> Void)?)
}

extension UNUserNotificationCenter: ReminderCenter {}

/// Swaps the whole schedule in one go, so an old schedule can't mix with a new one.
final class ReminderScheduler: @unchecked Sendable {
    static let shared = ReminderScheduler(center: UNUserNotificationCenter.current())

    private let center: any ReminderCenter
    private let lock = NSLock()

    init(center: any ReminderCenter) {
        self.center = center
    }

    func replaceAll(_ reminders: [HolidayReminder]) {
        lock.withLock {
            // A newer change cancels this one. Running late must not bring the old times back.
            guard !Task.isCancelled else { return }
            // This app only ever schedules daily reminders and heads-ups, and both are in the list.
            center.removeAllPendingNotificationRequests()
            center.removeAllDeliveredNotifications()
            for reminder in reminders {
                let content = UNMutableNotificationContent()
                content.title = reminder.title
                content.body = reminder.body
                content.sound = .default
                let trigger = UNCalendarNotificationTrigger(dateMatching: reminder.date, repeats: false)
                center.add(
                    UNNotificationRequest(identifier: reminder.id, content: content, trigger: trigger),
                    withCompletionHandler: nil
                )
            }
        }
    }
}

/// Must be installed before launch finishes, so a tap that launches the app isn't missed.
final class ReminderTapDelegate: NSObject, UNUserNotificationCenterDelegate, Sendable {
    static let shared = ReminderTapDelegate()

    let stream: AsyncStream<Void>
    private let continuation: AsyncStream<Void>.Continuation

    private override init() {
        (stream, continuation) = AsyncStream.makeStream(bufferingPolicy: .bufferingNewest(1))
        super.init()
    }

    func install() {
        UNUserNotificationCenter.current().delegate = self
    }

    // These use completion handlers on purpose. The async versions answer iOS from a background
    // thread, which crashes the app when someone taps a reminder.
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        continuation.yield()
        completionHandler()
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound])
    }
}
