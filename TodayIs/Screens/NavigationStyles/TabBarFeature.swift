//
//  TabBarFeature.swift
//  TodayIs
//
//  Created by Thomas Prezioso Jr on 10/31/23.
//

import ComposableArchitecture
import Foundation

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
        case listenForPlusChanges
        case plusChanged
    }

    @Dependency(\.reminderClient) var reminderClient
    @Dependency(\.plusClient) var plusClient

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

            case .listenForPlusChanges:
                return .run { send in
                    for await _ in plusClient.changes() { await send(.plusChanged) }
                }

            case .plusChanged:
                // Someone's own holidays show in the lists and the reminders.
                return .merge(
                    .send(.todayViewTab(.onAppear)), .send(.tomorrowViewTab(.onAppear)), .send(.reminder(.refresh))
                )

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
