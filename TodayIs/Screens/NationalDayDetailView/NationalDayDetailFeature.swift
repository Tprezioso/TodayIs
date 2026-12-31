//
//  NationalDayDetailFeature.swift
//  TodayIs
//
//  Created by Thomas Prezioso Jr on 10/24/23.
//

import SwiftUI
import ComposableArchitecture

@Reducer
struct NationalDayDomain {
    @ObservableState
    struct State: Equatable {
        var holiday: Holiday
    }

    enum Action {}

    var body: some ReducerOf<Self> {
        EmptyReducer()
    }
}

struct NationalDayDetailFeature: View {
    let store: StoreOf<NationalDayDomain>

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HolidayArtwork(holiday: store.holiday)
                    .frame(height: 200)

                Text(store.holiday.description)
                    .font(.title3)
                    .bold()

                VStack(alignment: .leading, spacing: 10) {
                    Label(
                        store.holiday.celebrationTitle,
                        systemImage: store.holiday.isSolemn == true ? "heart.fill" : "party.popper.fill"
                    )
                        .font(.headline)
                        .foregroundStyle(Color.accentColor)
                    Text(store.holiday.celebration)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
                .background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 10))

                VStack(spacing: 20) {
                    if let url = store.holiday.url {
                        Link(destination: url) {
                            TIButton(title: "Learn More")
                        }
                    }
                    ShareLink(
                        item: ShareCard(holiday: store.holiday),
                        preview: SharePreview(
                            "\(store.holiday.emoji) \(store.holiday.name)",
                            image: ShareCard(holiday: store.holiday)
                        )
                    ) {
                        TIButton(title: "Share")
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
        .foregroundStyle(Color.primary)
        .padding(.horizontal)
        .navigationTitle(store.holiday.name)
    }
}

#Preview {
    NavigationStack {
        NationalDayDetailFeature(store: .init(initialState: .init(holiday: Holiday.samples[0])) {
            NationalDayDomain()
        })
    }
}
