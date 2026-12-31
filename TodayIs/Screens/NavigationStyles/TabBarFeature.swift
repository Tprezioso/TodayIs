//
//  TabBarFeature.swift
//  TodayIs
//
//  Created by Thomas Prezioso Jr on 10/31/23.
//

import SwiftUI
import ComposableArchitecture

@Reducer
struct TabBarFeature {
    @ObservableState
    struct State {
        var todayViewTab = NationalDayListDomain.State()
        var tomorrowViewTab = NationalDayListDomain.State(isTodayView: false)
        var monthViewTab = MonthDomain.State()
        var scrapbookTab = ScrapbookFeature.State()
        var selectedTab: Tab = .today
        var reminder = ReminderFeature.State()
        var isReminderPresented = false
    }

    enum Action {
        case todayViewTab(NationalDayListDomain.Action)
        case reloadTodayView
        case tomorrowViewTab(NationalDayListDomain.Action)
        case monthViewTab(MonthDomain.Action)
        case scrapbookTab(ScrapbookFeature.Action)
        case selectedTabChanged(Tab)
        case reminder(ReminderFeature.Action)
        case reminderPresented(Bool)
        case becameActive
        case listenForReminderTaps
        case showToday
    }

    @Dependency(\.reminderClient) var reminderClient

    var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case let .selectedTabChanged(tab):
                state.selectedTab = tab
                return .none

            case .todayViewTab, .tomorrowViewTab, .monthViewTab, .scrapbookTab, .reminder:
                return .none

            case let .reminderPresented(isPresented):
                state.isReminderPresented = isPresented
                return .none

            case .becameActive:
                return .send(.reminder(.refresh))

            case .listenForReminderTaps:
                return .run { send in
                    for await _ in reminderClient.taps() {
                        await send(.showToday)
                    }
                }

            case .showToday:
                // Show today's list, whatever was open before.
                state.selectedTab = .today
                state.isReminderPresented = false
                state.todayViewTab.nationalDayDetailState = nil
                return .none
            
            case .reloadTodayView:
                switch state.selectedTab {
                case .today:
                    return .send(.todayViewTab(.onAppear))
                case .tomorrow:
                    return .send(.tomorrowViewTab(.onAppear))
                case .monthly, .scrapbook:
                    return .none
                case .more:
                    return .none
                }
            }
        }

        Scope(state: \.todayViewTab, action: \.todayViewTab) {
            NationalDayListDomain()
        }

        Scope(state: \.tomorrowViewTab, action: \.tomorrowViewTab) {
            NationalDayListDomain()
        }

        Scope(state: \.monthViewTab, action: \.monthViewTab) {
            MonthDomain()
        }

        Scope(state: \.scrapbookTab, action: \.scrapbookTab) {
            ScrapbookFeature()
        }

        Scope(state: \.reminder, action: \.reminder) {
            ReminderFeature()
        }
    }
}

enum Tab {
    case today, tomorrow, monthly, scrapbook, more
}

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
