//
//  MonthWatchView.swift
//  TodayIsWatchApp WatchKit Extension
//

import ComposableArchitecture
import SwiftUI

/// Pick a month, then a day, to look up any date.
struct MonthWatchView: View {
    @Bindable var store: StoreOf<MonthDomain>

    var body: some View {
        List(MonthDomain.State.Months.allCases, id: \.self) { month in
            Button(month.description.month) { store.send(.didTapHoliday(month)) }
        }
        .navigationTitle("Months")
        .navigationDestination(item: $store.scope(state: \.monthDayFeature, action: \.monthDayFeature)) { store in
            DayWatchView(store: store)
        }
    }
}

private struct DayWatchView: View {
    @Bindable var store: StoreOf<DayDomain>

    var body: some View {
        ScrollView {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 4), spacing: 6) {
                ForEach(1...store.day.description.days, id: \.self) { day in
                    Button {
                        store.send(.didTapDay(day))
                    } label: {
                        Text("\(day)")
                            .bold()
                            .frame(maxWidth: .infinity, minHeight: 38)
                            .background(Color.accentColor.opacity(0.35), in: .rect(cornerRadius: 10))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(store.day.description.month) \(day)")
                }
            }
        }
        .navigationTitle(store.day.description.month)
        .navigationDestination(item: $store.scope(state: \.selectedMonthState, action: \.selectedMonth)) { store in
            SelectedDayWatchView(store: store)
        }
    }
}

private struct SelectedDayWatchView: View {
    @Bindable var store: StoreOf<SelectedMonthDomain>

    var body: some View {
        HolidayWatchList(holidays: store.holidays, isLoading: store.isLoading) {
            store.send(.didTapHoliday($0))
        }
        .navigationTitle("\(store.month.description.month.prefix(3)) \(store.dayNumber)")
        .onAppear { store.send(.onAppear) }
        .navigationDestination(
            item: $store.scope(state: \.nationalDayDetailState, action: \.nationalDayDetail)
        ) { store in
            HolidayWatchDetailView(store: store)
        }
    }
}

#Preview {
    NavigationStack {
        MonthWatchView(store: .init(initialState: .init()) {
            MonthDomain()
        })
    }
}
