//
//  PhoneReminderClient.swift
//  TodayIs
//

import Dependencies
import Foundation
import UserNotifications
#if os(iOS)
import UIKit
#endif

/// The iPhone's note to the watch that it's sending the morning reminder. Apple Watch shows the
/// iPhone's notifications, so a second reminder from the watch app would be a duplicate.
struct PhoneReminder: Codable, Equatable, Sendable {
    var minuteOfDay: Int
    /// The last reminder the iPhone has scheduled.
    var through: Date
}

struct PhoneReminderClient: Sendable {
    /// On iPhone, tells the watch what is scheduled. Nil means nothing. Does nothing elsewhere.
    var publish: @Sendable (PhoneReminder?) async -> Void
    /// On the watch, what the iPhone is sending. Always nil elsewhere.
    var current: @Sendable () -> PhoneReminder?
    /// Clears the iPhone's note, for when the iPhone app is gone.
    var forget: @Sendable () -> Void
    /// Emits when the iPhone's note may have changed.
    var changes: @Sendable () -> AsyncStream<Void>
}

extension PhoneReminderClient: DependencyKey {
#if os(watchOS)
    static let liveValue: PhoneReminderClient = PhoneReminderClient(
        publish: { _ in },
        current: {
            NSUbiquitousKeyValueStore.default.data(forKey: CloudKey.phoneReminder)
                .flatMap { try? JSONDecoder().decode(PhoneReminder.self, from: $0) }
        },
        forget: { NSUbiquitousKeyValueStore.default.removeObject(forKey: CloudKey.phoneReminder) },
        changes: {
            AsyncStream { continuation in
                let task = Task {
                    let name = NSUbiquitousKeyValueStore.didChangeExternallyNotification
                    for await _ in NotificationCenter.default.notifications(named: name).map({ _ in () }) {
                        continuation.yield()
                    }
                }
                continuation.onTermination = { _ in task.cancel() }
            }
        }
    )
#else
    static let liveValue: PhoneReminderClient = PhoneReminderClient(
        publish: { reminder in
            // An iPad's notifications don't show on the watch.
            guard await MainActor.run(body: { UIDevice.current.userInterfaceIdiom == .phone }) else { return }
            let status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
            guard !Task.isCancelled else { return }
            let store = NSUbiquitousKeyValueStore.default
            if let reminder, status == .authorized, let data = try? JSONEncoder().encode(reminder) {
                store.set(data, forKey: CloudKey.phoneReminder)
            } else {
                store.removeObject(forKey: CloudKey.phoneReminder)
            }
        },
        current: { nil },
        forget: {},
        changes: { AsyncStream { $0.finish() } }
    )
#endif

    static let testValue: PhoneReminderClient = PhoneReminderClient(
        publish: { _ in },
        current: { nil },
        forget: {},
        changes: { AsyncStream { $0.finish() } }
    )
    static let previewValue: PhoneReminderClient = testValue
}

extension DependencyValues {
    var phoneReminderClient: PhoneReminderClient {
        get { self[PhoneReminderClient.self] }
        set { self[PhoneReminderClient.self] = newValue }
    }
}
