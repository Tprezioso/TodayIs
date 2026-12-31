//
//  MonthFeature.swift
//  TodayIs
//
//  Created by Thomas Prezioso Jr on 11/2/23.
//

import SwiftUI
import ComposableArchitecture

struct MonthFeature: View {
    let columns = [
        GridItem(.flexible()),
        GridItem(.flexible()),
        GridItem(.flexible())
    ]

    @Bindable var store: StoreOf<MonthDomain>
    @State var date = Date()
    var body: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: 50) {
                ForEach(MonthDomain.State.Months.allCases, id: \.self) { month in
                    Button {
                        store.send(.didTapHoliday(month))
                    } label: {
                        Text(month.description.month)
                            .bold()
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .frame(maxWidth: .infinity)
                            .foregroundColor(.accentColor)
                            .padding(.vertical)
                            .padding(.horizontal, 8)
                            .background {
                                RoundedRectangle(cornerRadius: 10)
                                    .fill(.white)
                                    .stroke(Color.accentColor, lineWidth: 3)
                            }
                    }

                }
            }
            .padding()
            .navigationTitle("Months")
        }
        .navigationDestination(item: $store.scope(state: \.monthDayFeature, action: \.monthDayFeature)) { store in
            DayFeature(store: store)
        }
    }
}

#Preview {
    MonthFeature(store: .init(initialState: .init()) {
        MonthDomain()
    })
}


struct DayFeature: View {
    let columns = [
        GridItem(.flexible()),
        GridItem(.flexible()),
        GridItem(.flexible()),
        GridItem(.flexible())
    ]
    @Bindable var store: StoreOf<DayDomain>
    @State var date = Date()
    var body: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: 20) {
                ForEach(1..<(store.day.description.days) + 1, id: \.self) { day in
                    Button {
                        store.send(.didTapDay(day))
                    } label: {
                        Text("\(day)")
                            .bold()
                            .frame(maxWidth: .infinity)
                            .foregroundColor(.accentColor)
                            .padding()
                            .background {
                                RoundedRectangle(cornerRadius: 10)
                                    .fill(.white)
                                    .stroke(Color.accentColor, lineWidth: 3)
                            }
                    }
                }
            }
            .padding(.horizontal)
            .navigationTitle("Months")
        }
        .navigationDestination(item: $store.scope(state: \.selectedMonthState, action: \.selectedMonth)) { store in
            SelectedMonthView(store: store)
        }
    }
}

#Preview {
    DayFeature(store: .init(initialState: .init(day: MonthDomain.State.Months.january)) {
        DayDomain()
    })
}
