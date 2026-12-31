//
//  ScrapbookWatchView.swift
//  TodayIsWatchApp WatchKit Extension
//

import ComposableArchitecture
import SwiftUI

struct ScrapbookWatchView: View {
    @Bindable var store: StoreOf<ScrapbookFeature>

    var body: some View {
        let pages = store.pages
        let count = pages.reduce(0) { $0 + $1.stamps.count }

        Group {
            if pages.isEmpty {
                ScrollView {
                    ContentUnavailableView(
                        "No Stamps Yet",
                        systemImage: "seal",
                        description: Text("Open one of today's holidays, celebrate it, then tap “I Celebrated!”")
                    )
                }
            } else {
                List {
                    Text(count == 1 ? "1 holiday celebrated" : "\(count) holidays celebrated")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .listRowBackground(Color.clear)
                    ForEach(pages) { page in
                        Section(page.title) {
                            ForEach(page.stamps) { stamp in
                                Button {
                                    store.send(.didTapStamp(stamp.holiday))
                                } label: {
                                    HolidayWatchRow(holiday: stamp.holiday, detail: stamp.celebration.dateText)
                                }
                                .listRowBackground(RoundedRectangle(cornerRadius: 14).fill(stamp.holiday.gradient))
                                .swipeActions {
                                    Button("Remove Stamp", systemImage: "trash", role: .destructive) {
                                        store.send(.didRemoveStamp(stamp.id), animation: .default)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("Scrapbook")
        .navigationDestination(item: $store.scope(state: \.detail, action: \.detail)) { store in
            HolidayWatchDetailView(store: store)
        }
    }
}

#Preview {
    NavigationStack {
        ScrapbookWatchView(store: Store(initialState: ScrapbookFeature.State()) { ScrapbookFeature() })
    }
}
