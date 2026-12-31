//
//  ReminderWatchView.swift
//  TodayIsWatchApp WatchKit Extension
//

import ComposableArchitecture
import SwiftUI

struct ReminderWatchView: View {
    let store: StoreOf<ReminderFeature>

    var body: some View {
        Form {
            if let phoneReminder = store.phoneReminder {
                Section {
                    Label("On from your iPhone at \(timeText(phoneReminder.minuteOfDay))", systemImage: "iphone")
                } footer: {
                    Text("To change it, open Today Is on your iPhone.")
                }
                Section {
                    Button("Use This Watch") { store.send(.useThisDevice) }
                } footer: {
                    Text("Only if you no longer have the iPhone app.")
                }
            } else {
                Section {
                    Toggle(
                        "Morning Reminder",
                        isOn: Binding(get: { store.isOn }, set: { store.send(.toggled($0)) })
                    )
                    if store.isOn {
                        DatePicker("Time", selection: time, displayedComponents: .hourAndMinute)
                    }
                } footer: {
                    if store.isPermissionDenied {
                        // Apps on Apple Watch can't open Settings themselves.
                        Text("Notifications are turned off for Today Is. Allow them in Settings, then turn the reminder on here.")
                    } else {
                        Text("Start every day with a holiday you didn't know you needed.")
                    }
                }
            }
        }
        .navigationTitle("Reminder")
        .task { await store.send(.listenForPhone).finish() }
    }

    private func date(at minuteOfDay: Int) -> Date {
        Calendar.current.date(
            bySettingHour: minuteOfDay / 60, minute: minuteOfDay % 60, second: 0, of: Date()
        ) ?? Date()
    }

    private func timeText(_ minuteOfDay: Int) -> String {
        date(at: minuteOfDay).formatted(date: .omitted, time: .shortened)
    }

    private var time: Binding<Date> {
        Binding(
            get: { date(at: store.minuteOfDay) },
            set: {
                let parts = Calendar.current.dateComponents([.hour, .minute], from: $0)
                store.send(.timeChanged(minuteOfDay: parts.hour! * 60 + parts.minute!))
            }
        )
    }
}

#Preview {
    NavigationStack {
        ReminderWatchView(store: Store(initialState: ReminderFeature.State()) { ReminderFeature() })
    }
}
