//
//  MonthDomain.swift
//  TodayIs
//

import ComposableArchitecture
import Foundation

@Reducer
struct MonthDomain {
    @ObservableState
    struct State {
        var isLoading = false
        var isShowingDays = false
        @Presents var monthDayFeature: DayDomain.State?


       public enum Months: String, Equatable, CaseIterable {
           case january, february, march, april, may, june, july, august, september, october, november, december
           public var number: Int { Self.allCases.firstIndex(of: self)! + 1 }
           public var description: (month: String, days: Int) {
                switch self {
                case .january:
                    return ("January", 31)
                case .february:
                    return ("February", 29)
                case .march:
                    return ("March", 31)
                case .april:
                    return ("April", 30)
                case .may:
                    return ("May", 31)
                case .june:
                    return ("June", 30)
                case .july:
                    return ("July", 31)
                case .august:
                    return ("August", 31)
                case .september:
                    return ("September", 30)
                case .october:
                    return ("October", 31)
                case .november:
                    return ("November", 30)
                case .december:
                    return ("December", 31)
                }
            }
        }
    }

    enum Action {
        case monthDayFeature(PresentationAction<DayDomain.Action>)
        case didTapHoliday(MonthDomain.State.Months)
    }

    @Dependency(\.currentHolidayClient) var currentHolidayClient
    var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case let .didTapHoliday(holiday):
                state.monthDayFeature = .init(day: holiday)
                return .none
            
            case .monthDayFeature:
                return .none
            }
        }
        .ifLet(\.$monthDayFeature, action: \.monthDayFeature) {
            DayDomain()
        }
    }
}

@Reducer
struct DayDomain {
    @ObservableState
    struct State {
        init(day: MonthDomain.State.Months) {
            self.day = day
        }
        var day: MonthDomain.State.Months
        var selectedDay = "1"
        @Presents var selectedMonthState: SelectedMonthDomain.State?
    }

    enum Action {
        case selectedMonth(PresentationAction<SelectedMonthDomain.Action>)
        case didTapDay(Int)
    }

    var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            
            case .selectedMonth:
                return .none

            case let .didTapDay(number):
                state.selectedMonthState = .init(dayNumber: number, month: state.day)
                return .none

            }
        }
        .ifLet(\.$selectedMonthState, action: \.selectedMonth) {
            SelectedMonthDomain()
        }
    }
}

@Reducer
struct SelectedMonthDomain {
    @ObservableState
    struct State {
        init(dayNumber: Int, month: MonthDomain.State.Months) {
            self.dayNumber = dayNumber
            self.month = month
        }

        var isLoading = false
        var dayNumber: Int
        var month: MonthDomain.State.Months
        var holidays = [Holiday]()
        @Presents var nationalDayDetailState: NationalDayDomain.State?
    }

    enum Action {
        case onAppear
        case didReceiveHolidays(Result<[Holiday], any Error>)
        case nationalDayDetail(PresentationAction<NationalDayDomain.Action>)
        case didTapHoliday(Holiday)
    }

    @Dependency(\.currentHolidayClient) var currentHolidayClient
    var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case .onAppear:
                state.isLoading = true
                return .run { [state] send in
                    await send(
                        .didReceiveHolidays(
                            Result {
                                try await currentHolidayClient.getMonthsHolidays(state.month.number, state.dayNumber)
                            }
                        )
                    )
                }
            case let .didReceiveHolidays(result):
                state.isLoading = false
                switch result {
                case let .success(holidays):
                    state.holidays = holidays
                    return .none

                case .failure:
                    return .none
                }
                
            case .nationalDayDetail:
                return .none

            case let .didTapHoliday(holiday):
                state.nationalDayDetailState = .init(holiday: holiday)
                return .none
            }
        }
        .ifLet(\.$nationalDayDetailState, action: \.nationalDayDetail) {
            NationalDayDomain()
        }
    }
}
