//
//  TabBarFeatureView.swift
//  TodayIs
//

import ComposableArchitecture
import SwiftUI

struct TabBarFeatureView: View {
    @Bindable var store: StoreOf<TabBarFeature>
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        TabView(selection: $store.selectedTab.sending(\.selectedTabChanged)) {
            NavigationStack {
                NationalDayListFeature(
                    store: self.store.scope(
                        state: \.todayViewTab,
                        action: \.todayViewTab
                    )
                )
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            store.send(.reminderPresented(true))
                        } label: {
                            Label(
                                "Morning Reminder",
                                systemImage: store.reminder.isOn ? "bell.fill" : "bell"
                            )
                        }
                    }
                }
            }
            .tabItem { Label("Today", systemImage: "calendar") }
            .tag(Tab.today)

            NavigationStack {
                NationalDayListFeature(
                    store: self.store.scope(
                        state: \.tomorrowViewTab,
                        action: \.tomorrowViewTab
                    )
                )
            }
            .tabItem { Label("Tomorrow", systemImage: "calendar.badge.plus") }
            .tag(Tab.tomorrow)

            NavigationStack {
                MonthFeature(
                    store: self.store.scope(
                        state: \.monthViewTab,
                        action: \.monthViewTab
                    )
                )
            }
            .tabItem { Label("Month", systemImage: "calendar.badge.clock") }
            .tag(Tab.monthly)

            NavigationStack {
                ScrapbookView(store: store.scope(state: \.scrapbookTab, action: \.scrapbookTab))
            }
            .tabItem { Label("Scrapbook", systemImage: "seal") }
            .tag(Tab.scrapbook)

            NavigationStack {
                MoreView(reminderStore: store.scope(state: \.reminder, action: \.reminder))
                    .navigationTitle("More")
            }
            .tabItem {
                Label("More", systemImage: "ellipsis")
            }
            .tag(Tab.more)
        }
        .onTapGesture(count: 2) {
            store.send(.reloadTodayView)
        }
        .tint(.red)
        .sheet(isPresented: $store.isReminderPresented.sending(\.reminderPresented)) {
            NavigationStack {
                ReminderView(store: store.scope(state: \.reminder, action: \.reminder))
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Done") { store.send(.reminderPresented(false)) }
                        }
                    }
            }
            .presentationDetents([.medium, .large])
            .tint(.red)
        }
        .task { await store.send(.listenForReminderTaps).finish() }
        .task { await store.send(.listenForPlusChanges).finish() }
        // The only link into the app is the one on the widgets.
        .onOpenURL { _ in store.send(.showToday) }
        .onChange(of: scenePhase, initial: true) {
            if scenePhase == .active { store.send(.becameActive) }
        }
    }
}


#Preview {
    TabBarFeatureView(store: .init(initialState: TabBarFeature.State()) {
        TabBarFeature()
    })
}
