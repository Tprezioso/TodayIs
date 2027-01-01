//
//  ScrapbookFeature.swift
//  TodayIs
//

import ComposableArchitecture
import Foundation

@Reducer
struct ScrapbookFeature {
    @ObservableState
    struct State: Equatable {
        @Shared(.celebrations) var celebrations
        @Presents var detail: NationalDayDomain.State?

        /// Newest first, grouped by month.
        var pages: [ScrapbookPage] {
            // Someone's own holiday keeps its stamps even after it's removed.
            let own = PlusStorage.shared.data.customs.values.map(\.holiday)
            let holidays = Dictionary((own + HolidayStore.bundled.holidays).map { ($0.id, $0) }) { first, _ in first }
            var pages: [ScrapbookPage] = []
            for celebration in celebrations.reversed() {
                // A holiday could be renamed or dropped in a later version of the app.
                guard let holiday = holidays[celebration.holidayID] else { continue }
                let stamp = ScrapbookPage.Stamp(celebration: celebration, holiday: holiday)
                if pages.last?.title == celebration.monthText {
                    pages[pages.count - 1].stamps.append(stamp)
                } else {
                    pages.append(ScrapbookPage(title: celebration.monthText, stamps: [stamp]))
                }
            }
            return pages
        }
    }

    enum Action {
        case didTapStamp(Holiday)
        case didRemoveStamp(Celebration.ID)
        case detail(PresentationAction<NationalDayDomain.Action>)
    }

    var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case let .didTapStamp(holiday):
                state.detail = .init(holiday: holiday)
                return .none

            case let .didRemoveStamp(id):
                state.$celebrations.withLock { $0.removeAll { $0.id == id } }
                return .none

            case .detail:
                return .none
            }
        }
        .ifLet(\.$detail, action: \.detail) {
            NationalDayDomain()
        }
    }
}

struct ScrapbookPage: Equatable, Identifiable {
    struct Stamp: Equatable, Identifiable {
        var celebration: Celebration
        var holiday: Holiday
        var id: Celebration.ID { celebration.id }
    }

    var title: String
    var stamps: [Stamp]
    var id: String { title }
}
