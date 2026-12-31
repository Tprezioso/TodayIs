//
//  NationalDayListFeature.swift
//  TodayIs
//
//  Created by Thomas Prezioso Jr on 10/18/23.
//

import SwiftUI
import ComposableArchitecture

struct NationalDayListFeature: View {
    @Bindable var store: StoreOf<NationalDayListDomain>
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        VStack {
            ScrollViewReader { value in
                ScrollView {
                    if store.holidays.isEmpty && !store.isLoading {
                        EmptyState(message: "No holidays found for this day.")
                    }
                    LazyVGrid(columns: HolidayView.columns, spacing: 20) {
                        ForEach(store.holidays, id: \.self) { holiday in
                            Button {
                                store.send(.didTapHoliday(holiday))
                            } label: {
                                HolidayView(holiday: holiday)
                            }
                            .id(holiday)
                            .scrollTransition(.interactive, axis: .vertical) { view, phase in
                                view.opacity(phase.value > 0 ? 0.1 : 1)
                                    .blur(radius: phase.value > 0 ? 5 : 0)
                            }
                        }
                    }.scrollTargetLayout()
                }.scrollTargetBehavior(.viewAligned)
                    .onChange(of: store.holidays) {
                        withAnimation {
                            value.scrollTo(store.holidays.first, anchor: .top)
                        }
                    }
            }.refreshable {
                await store.send(.onAppear).finish()
            }
        }
        .navigationTitle(store.isTodayView ? "Today's Holidays" : "Tomorrow's Holidays")
        .onAppear { store.send(.onAppear) }
        .foregroundColor(.white)
        .padding()
        .navigationDestination(item: $store.scope(state: \.nationalDayDetailState, action: \.nationalDayDetail)) { store in
            NationalDayDetailFeature(store: store)
        }
        .onChange(of: scenePhase) {
            switch scenePhase {
            case .active:
                store.send(.onAppear)
            default:
                break
            }
        }
    }
}

#Preview {
    NationalDayListFeature(store: .init(initialState: .init()) {
        NationalDayListDomain()
    })
}
