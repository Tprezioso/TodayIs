//
//  NationalDayDomain.swift
//  TodayIs
//

import ComposableArchitecture
import Foundation

@Reducer
struct NationalDayDomain {
    @ObservableState
    struct State: Equatable {
        var holiday: Holiday
        @Shared(.celebrations) var celebrations
        @Shared(.hasAskedForReview) var hasAskedForReview

        init(holiday: Holiday) {
            self.holiday = holiday
        }

        /// The most recent stamp for this holiday, from any year.
        var latestStamp: Celebration? {
            celebrations.last { $0.holidayID == holiday.id }
        }
    }

    enum Action {
        case didTapOtherHoliday(Holiday)
        case didTapStampButton
        case reviewDelayEnded
    }

    private enum CancelID { case review }

    @Dependency(\.date.now) var now
    @Dependency(\.calendar) var calendar
    @Dependency(\.continuousClock) var clock
    @Dependency(\.reviewClient) var reviewClient

    var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case let .didTapOtherHoliday(holiday):
                state.holiday = holiday
                return .cancel(id: CancelID.review)

            case .didTapStampButton:
                var gregorian = Calendar(identifier: .gregorian)
                gregorian.timeZone = calendar.timeZone
                let stamp = Celebration(holidayID: state.holiday.id, on: now, calendar: gregorian)
                state.$celebrations.withLock { celebrations in
                    if celebrations.contains(where: { $0.id == stamp.id }) {
                        celebrations.removeAll { $0.id == stamp.id }
                    } else {
                        celebrations.append(stamp)
                    }
                }

                // Ask once, right after someone celebrates. Never on a day of remembrance.
                guard
                    state.latestStamp == stamp,
                    state.celebrations.count >= ReviewClient.stampsNeeded,
                    !state.hasAskedForReview,
                    state.holiday.isSolemn != true
                else { return .cancel(id: CancelID.review) }
                return .run { send in
                    // Let the stamp land first.
                    try await clock.sleep(for: .seconds(2))
                    await send(.reviewDelayEnded)
                }
                .cancellable(id: CancelID.review, cancelInFlight: true)

            case .reviewDelayEnded:
                state.$hasAskedForReview.withLock { $0 = true }
                return .run { _ in await reviewClient.request() }
            }
        }
    }
}
