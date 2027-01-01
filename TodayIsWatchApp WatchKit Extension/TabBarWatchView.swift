//
//  TabBarWatchView.swift
//  TodayIsWatchApp WatchKit Extension
//
//  Created by Thomas Prezioso Jr on 9/10/21.
//

import ComposableArchitecture
import SwiftUI

/// The same tabs as the iPhone app, as pages to swipe between.
struct TabBarWatchView: View {
    @Bindable var store: StoreOf<TabBarFeature>
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        TabView(selection: $store.selectedTab.sending(\.selectedTabChanged)) {
            NavigationStack {
                HolidayWatchView(store: store.scope(state: \.todayViewTab, action: \.todayViewTab))
            }
            .tag(Tab.today)

            NavigationStack {
                HolidayWatchView(store: store.scope(state: \.tomorrowViewTab, action: \.tomorrowViewTab))
            }
            .tag(Tab.tomorrow)

            NavigationStack {
                MonthWatchView(store: store.scope(state: \.monthViewTab, action: \.monthViewTab))
            }
            .tag(Tab.monthly)

            NavigationStack {
                ScrapbookWatchView(store: store.scope(state: \.scrapbookTab, action: \.scrapbookTab))
            }
            .tag(Tab.scrapbook)

            NavigationStack {
                ReminderWatchView(store: store.scope(state: \.reminder, action: \.reminder))
            }
            .tag(Tab.more)
        }
        .tabViewStyle(.page)
        .task { await store.send(.listenForReminderTaps).finish() }
        .task { await store.send(.listenForPlusChanges).finish() }
        // The only link into the app is the one on the complications.
        .onOpenURL { _ in store.send(.showToday) }
        .onChange(of: scenePhase, initial: true) {
            if scenePhase == .active { store.send(.becameActive) }
        }
    }
}

#Preview {
    TabBarWatchView(store: .init(initialState: .init()) {
        TabBarFeature()
    })
}
