//
//  ScrapbookFeature.swift
//  TodayIs
//

import ComposableArchitecture
import SwiftUI

@Reducer
struct ScrapbookFeature {
    @ObservableState
    struct State: Equatable {
        @Shared(.celebrations) var celebrations
        @Presents var detail: NationalDayDomain.State?

        /// Newest first, grouped by month.
        var pages: [ScrapbookPage] {
            let holidays = Dictionary(HolidayStore.bundled.holidays.map { ($0.id, $0) }) { first, _ in first }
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

struct ScrapbookView: View {
    @Bindable var store: StoreOf<ScrapbookFeature>

    var body: some View {
        let pages = store.pages
        let count = pages.reduce(0) { $0 + $1.stamps.count }

        ScrollView {
            if pages.isEmpty {
                ContentUnavailableView(
                    "No Stamps Yet",
                    systemImage: "seal",
                    description: Text("Open one of today's holidays, celebrate it, then tap “I Celebrated!”")
                )
                .padding(.top, 80)
            } else {
                LazyVStack(alignment: .leading, spacing: 24) {
                    Text(count == 1 ? "1 holiday celebrated" : "\(count) holidays celebrated")
                        .foregroundStyle(.secondary)
                    ForEach(pages) { page in
                        VStack(alignment: .leading, spacing: 12) {
                            Text(page.title)
                                .font(.title2)
                                .bold()
                                .accessibilityAddTraits(.isHeader)
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 12)], spacing: 12) {
                                ForEach(page.stamps) { stamp in
                                    Button {
                                        store.send(.didTapStamp(stamp.holiday))
                                    } label: {
                                        StampCard(stamp: stamp)
                                    }
                                    .buttonStyle(.plain)
                                    .contextMenu {
                                        Button("Remove Stamp", systemImage: "trash", role: .destructive) {
                                            store.send(.didRemoveStamp(stamp.id), animation: .default)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
                .padding()
            }
        }
        .navigationTitle("Scrapbook")
        .navigationDestination(item: $store.scope(state: \.detail, action: \.detail)) { store in
            NationalDayDetailFeature(store: store)
        }
    }
}

private struct StampCard: View {
    let stamp: ScrapbookPage.Stamp

    var body: some View {
        VStack(spacing: 6) {
            Text(stamp.holiday.emoji)
                .font(.system(size: 44))
                .accessibilityHidden(true)
            Text(stamp.holiday.name)
                .font(.caption)
                .bold()
                .lineLimit(3)
                .multilineTextAlignment(.center)
                .frame(maxHeight: .infinity)
            Text(stamp.celebration.dateText)
                .font(.caption2)
                .opacity(0.85)
        }
        .foregroundStyle(.white)
        .padding(10)
        .frame(maxWidth: .infinity, minHeight: 150)
        .background(stamp.holiday.gradient, in: .rect(cornerRadius: 10))
        .overlay {
            RoundedRectangle(cornerRadius: 7)
                .strokeBorder(.white.opacity(0.6), style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                .padding(4)
        }
        .accessibilityElement(children: .combine)
    }
}

/// The ink stamp shown on a holiday's picture once it's been celebrated.
struct InkStamp: View {
    let text: String
    let date: String

    var body: some View {
        VStack(spacing: 2) {
            Text(text.uppercased())
                .font(.system(size: 20, weight: .heavy, design: .rounded))
            Text(date.uppercased())
                .font(.system(size: 13, weight: .bold, design: .rounded))
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(.black.opacity(0.25), in: .rect(cornerRadius: 8))
        .overlay { RoundedRectangle(cornerRadius: 8).strokeBorder(.white, lineWidth: 3) }
        .rotationEffect(.degrees(-10))
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    NavigationStack {
        ScrapbookView(store: Store(initialState: ScrapbookFeature.State()) { ScrapbookFeature() })
    }
}
