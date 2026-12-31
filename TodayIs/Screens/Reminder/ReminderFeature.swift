//
//  ReminderFeature.swift
//  TodayIs
//

import ComposableArchitecture
import SwiftUI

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
    }

    enum Action {
        /// The app opened, so top up the scheduled reminders.
        case refresh
        case toggled(Bool)
        case permissionReceived(Bool)
        case timeChanged(minuteOfDay: Int)
    }

    private enum CancelID { case schedule }

    @Dependency(\.reminderClient) var reminderClient
    @Dependency(\.date.now) var now
    @Dependency(\.calendar) var calendar

    var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case .refresh:
                return state.isOn ? schedule(state) : .none

            case .toggled(true):
                return .run { send in
                    await send(.permissionReceived(reminderClient.requestPermission()))
                }

            case .toggled(false):
                state.$isOn.withLock { $0 = false }
                return .run { _ in await reminderClient.replaceAll([]) }
                    .cancellable(id: CancelID.schedule, cancelInFlight: true)

            case let .permissionReceived(isAllowed):
                state.isPermissionDenied = !isAllowed
                state.$isOn.withLock { $0 = isAllowed }
                return isAllowed ? schedule(state) : .none

            case let .timeChanged(minuteOfDay):
                state.$minuteOfDay.withLock { $0 = minuteOfDay }
                return state.isOn ? schedule(state) : .none
            }
        }
    }

    private func schedule(_ state: State) -> Effect<Action> {
        let reminders = HolidayReminder.upcoming(
            from: now,
            minuteOfDay: state.minuteOfDay,
            calendar: calendar,
            store: .bundled
        )
        return .run { _ in await reminderClient.replaceAll(reminders) }
            .cancellable(id: CancelID.schedule, cancelInFlight: true)
    }
}

struct ReminderView: View {
    let store: StoreOf<ReminderFeature>
    @Environment(\.openURL) private var openURL

    var body: some View {
        Form {
            Section {
                Toggle(
                    "Morning Reminder",
                    isOn: Binding(get: { store.isOn }, set: { store.send(.toggled($0)) })
                )
                if store.isOn {
                    DatePicker("Time", selection: time, displayedComponents: .hourAndMinute)
                }
            } footer: {
                Text("Start every day with a holiday you didn't know you needed.")
            }

            if store.isPermissionDenied {
                Section {
                    Button("Open Settings") {
                        openURL(URL(string: UIApplication.openNotificationSettingsURLString)!)
                    }
                } footer: {
                    Text("Notifications are turned off for Today Is. Allow them in Settings, then turn the reminder on here.")
                }
            }
        }
        .navigationTitle("Reminder")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var time: Binding<Date> {
        Binding(
            get: {
                Calendar.current.date(
                    bySettingHour: store.minuteOfDay / 60,
                    minute: store.minuteOfDay % 60,
                    second: 0,
                    of: Date()
                ) ?? Date()
            },
            set: {
                let parts = Calendar.current.dateComponents([.hour, .minute], from: $0)
                store.send(.timeChanged(minuteOfDay: parts.hour! * 60 + parts.minute!))
            }
        )
    }
}

#Preview {
    NavigationStack {
        ReminderView(store: Store(initialState: ReminderFeature.State()) { ReminderFeature() })
    }
}
