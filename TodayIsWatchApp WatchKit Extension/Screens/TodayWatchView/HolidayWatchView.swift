//
//  HolidayWatchView.swift
//  TodayIsWatchApp WatchKit Extension
//
//  Created by Thomas Prezioso Jr on 9/10/21.
//

import ComposableArchitecture
import SwiftUI

/// Today's or tomorrow's holidays.
struct HolidayWatchView: View {
    @Bindable var store: StoreOf<NationalDayListDomain>
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        HolidayWatchList(holidays: store.holidays, isLoading: store.isLoading) {
            store.send(.didTapHoliday($0))
        }
        .navigationTitle(store.isTodayView ? "Today" : "Tomorrow")
        .onAppear { store.send(.onAppear) }
        .onChange(of: scenePhase) {
            // The day may have changed since the app was last open.
            if scenePhase == .active { store.send(.onAppear) }
        }
        .navigationDestination(
            item: $store.scope(state: \.nationalDayDetailState, action: \.nationalDayDetail)
        ) { store in
            HolidayWatchDetailView(store: store)
        }
    }
}

struct HolidayWatchList: View {
    let holidays: [Holiday]
    let isLoading: Bool
    let onTap: (Holiday) -> Void

    var body: some View {
        List(holidays) { holiday in
            Button {
                onTap(holiday)
            } label: {
                HolidayWatchRow(holiday: holiday)
            }
            .listRowBackground(RoundedRectangle(cornerRadius: 14).fill(holiday.gradient))
        }
        .overlay {
            if holidays.isEmpty && !isLoading {
                EmptyState(message: "No holidays found for this day.")
            }
        }
    }
}

struct HolidayWatchRow: View {
    let holiday: Holiday
    var detail: String?

    var body: some View {
        HStack(spacing: 8) {
            Text(holiday.emoji)
                .font(.title2)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(holiday.name)
                    .font(.headline)
                if let detail {
                    Text(detail)
                        .font(.caption2)
                        .opacity(0.85)
                }
            }
        }
        .foregroundStyle(.white)
        .padding(.vertical, 6)
    }
}

#Preview {
    NavigationStack {
        HolidayWatchView(store: .init(initialState: .init()) {
            NationalDayListDomain()
        })
    }
}
