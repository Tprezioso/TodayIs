//
//  SelectedMonthView.swift
//  TodayIs
//
//  Created by Thomas Prezioso Jr on 10/1/22.
//

import SwiftUI
import ComposableArchitecture

struct SelectedMonthView: View {
    @Bindable var store: StoreOf<SelectedMonthDomain>
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        VStack {
            if store.isLoading {
                ProgressView().controlSize(.large)
            }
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
                        .scrollTransition(.interactive, axis: .vertical) { view, phase in
                            view.opacity(phase.value > 0 ? 0.1 : 1)
                                .blur(radius: phase.value > 0 ? 5 : 0)
                        }
                    }
                }.scrollTargetLayout()
            }.scrollTargetBehavior(.viewAligned)
        }
        .navigationTitle("\(store.month.description.month) \(store.dayNumber) Holidays")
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

struct SelectedMonthView_Previews: PreviewProvider {
    static var previews: some View {
        SelectedMonthView(store: .init(initialState: .init(dayNumber: 1, month: .january)) {
            SelectedMonthDomain()
        })
    }
}

//class SelectedMonthViewModel: ObservableObject {
//    @Published var holidayDictionary = [Dictionary<Int, [Holiday]>.Element]()
//    @Published var holiday = [Holiday]()
//    @Published var alertItem: AlertItem?
//    @Published var isLoading = false
//    @Published var isHolidaysEmpty = false
//    
//    func getHolidays(for selectedMonth: String) {
//        isLoading = true
//        NetworkManager.shared.getHolidaysForMonth(selectedMonth) { result in
//            DispatchQueue.main.async { [weak self] in
//                self?.isLoading = false
//                switch result {
//                case .success(let holidays):
//                    if holidays.isEmpty {
//                        self?.isHolidaysEmpty = true
//                    } else {
//                        self?.holiday = holidays
//                        self?.isHolidaysEmpty = false
//                    }
//                case .failure(let error):
//                    switch error {
//                    case .invalidData:
//                        self?.alertItem = AlertContext.invalidData
//                        
//                    case .invalidURL:
//                        self?.alertItem = AlertContext.invalidURL
//                        
//                    case .invalidResponse:
//                        self?.alertItem = AlertContext.invalidResponse
//                        
//                    case .unableToComplete:
//                        self?.alertItem = AlertContext.unableToComplete
//                    }
//                }
//            }
//        }
//    }
//    
//    func sortHolidaysIntoSection(holidays: [Holiday]) -> [Dictionary<Int, [Holiday]>.Element] {
//        let groupByCategory = Dictionary(grouping: holidays) { (device) -> Int in
//            return device.section!
//        }
//        return groupByCategory.sorted{ $0.key < $1.key }
//    }
//}
