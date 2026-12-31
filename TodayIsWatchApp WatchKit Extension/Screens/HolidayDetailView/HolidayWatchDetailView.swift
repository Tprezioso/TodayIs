//
//  HolidayWatchDetailView.swift
//  TodayIsWatchApp WatchKit Extension
//
//  Created by Thomas Prezioso Jr on 9/24/21.
//

import SwiftUI
import ComposableArchitecture

public struct HolidayDetailDomain: Reducer {
    public struct State: Equatable {
        var holiday: Holiday
    }

    public enum Action: Equatable {}

    public var body: some ReducerOf<Self> {
        EmptyReducer()
    }
}

struct HolidayWatchDetailView: View {
    let store: StoreOf<HolidayDetailDomain>

    var body: some View {
        WithViewStore(store, observe: \.holiday) { viewStore in
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    Text(viewStore.emoji)
                        .font(.system(size: 50))
                        .frame(maxWidth: .infinity)
                        .accessibilityHidden(true)
                    Text(viewStore.name)
                        .font(.headline)
                    Text(viewStore.description)
                    Text(viewStore.celebrationTitle)
                        .font(.headline)
                        .foregroundStyle(Color.accentColor)
                    Text(viewStore.celebration)
                }
            }
        }
    }
}

struct HolidayWatchDetailView_Previews: PreviewProvider {
    static var previews: some View {
        HolidayWatchDetailView(store: .init(initialState: .init(holiday: Holiday.samples[0])) {
            HolidayDetailDomain()
        })
    }
}
