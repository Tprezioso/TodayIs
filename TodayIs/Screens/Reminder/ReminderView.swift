//
//  ReminderView.swift
//  TodayIs
//

import ComposableArchitecture
import SwiftUI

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
