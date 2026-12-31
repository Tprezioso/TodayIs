//
//  NationalDayListDomain.swift
//  TodayIs
//

import ComposableArchitecture
import Foundation

@Reducer
struct NationalDayListDomain {
    @ObservableState
    struct State {
        init(isTodayView: Bool = true) {
            self.isTodayView = isTodayView
        }

        var isTodayView: Bool
        var holidays = [Holiday]()
        var isLoading = false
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
                return .run { [isToday = state.isTodayView] send in
                    await send(
                        .didReceiveHolidays(
                            Result {
                                try await currentHolidayClient.getCurrentHoliday(isToday)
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
