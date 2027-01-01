//
//  ReminderFeature.swift
//  TodayIs
//

import ComposableArchitecture
import Foundation

extension SharedKey where Self == AppStorageKey<Bool>.Default {
    static var reminderIsOn: Self { Self[.appStorage("reminderIsOn"), default: false] }
}

extension SharedKey where Self == AppStorageKey<Int>.Default {
    /// Minutes after midnight. Defaults to 8:00 in the morning.
    static var reminderMinuteOfDay: Self { Self[.appStorage("reminderMinuteOfDay"), default: 8 * 60] }
}

@Reducer
struct ReminderFeature {
    @ObservableState
    struct State: Equatable {
        @Shared(.reminderIsOn) var isOn
        @Shared(.reminderMinuteOfDay) var minuteOfDay
        var isPermissionDenied = false
        /// Only on the watch: the iPhone is sending the reminder, so the watch stays quiet.
        var phoneReminder: PhoneReminder?
    }

    enum Action {
        /// The app opened, so top up the scheduled reminders.
        case refresh
        case toggled(Bool)
        case permissionReceived(Bool)
        case timeChanged(minuteOfDay: Int)
        case listenForPhone
        /// The iPhone app is gone, so remind here.
        case useThisDevice
    }

    private enum CancelID { case schedule }

    @Dependency(\.reminderClient) var reminderClient
    @Dependency(\.plusClient) var plusClient
    @Dependency(\.phoneReminderClient) var phoneReminderClient
    @Dependency(\.date.now) var now
    @Dependency(\.calendar) var calendar

    var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case .refresh:
                state.phoneReminder = phoneReminderClient.current().flatMap { $0.through > now ? $0 : nil }
                if state.phoneReminder != nil { return clear() }
                return schedule(state)

            case .listenForPhone:
                return .run { send in
                    for await _ in phoneReminderClient.changes() { await send(.refresh) }
                }

            case .useThisDevice:
                phoneReminderClient.forget()
                state.phoneReminder = nil
                return .send(.toggled(true))

            case .toggled(true):
                return .run { send in
                    await send(.permissionReceived(reminderClient.requestPermission()))
                }

            case .toggled(false):
                state.$isOn.withLock { $0 = false }
                return schedule(state)

            case let .permissionReceived(isAllowed):
                state.isPermissionDenied = !isAllowed
                state.$isOn.withLock { $0 = isAllowed }
                return isAllowed ? schedule(state) : .none

            case let .timeChanged(minuteOfDay):
                state.$minuteOfDay.withLock { $0 = minuteOfDay }
                return schedule(state)
            }
        }
    }

    private func clear() -> Effect<Action> {
        .run { _ in
            await reminderClient.replaceAll([])
            await phoneReminderClient.publish(nil)
        }
        .cancellable(id: CancelID.schedule, cancelInFlight: true)
    }

    private func schedule(_ state: State) -> Effect<Action> {
        let data = plusClient.data()
        let store = HolidayStore.with(data)
#if os(watchOS)
        // The iPhone sends these, and its notifications show on the watch.
        let headsUps: [HolidayReminder] = []
#else
        let headsUps = HolidayReminder.headsUps(
            from: now, minuteOfDay: state.minuteOfDay, pins: data.pins, calendar: calendar, store: store
        )
#endif
        let daily = !state.isOn ? [] : HolidayReminder.upcoming(
            from: now,
            minuteOfDay: state.minuteOfDay,
            days: HolidayReminder.daysToSchedule - headsUps.count,
            calendar: calendar,
            store: store
        )
        let reminders = daily + headsUps
        let note = daily.last
            .flatMap { calendar.date(from: $0.date) }
            .map { PhoneReminder(minuteOfDay: state.minuteOfDay, through: $0) }
        return .run { _ in
            await reminderClient.replaceAll(reminders)
            await phoneReminderClient.publish(note)
        }
        .cancellable(id: CancelID.schedule, cancelInFlight: true)
    }
}
