//
//  ScrapbookView.swift
//  TodayIs
//

import ComposableArchitecture
import SwiftUI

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

#Preview {
    NavigationStack {
        ScrapbookView(store: Store(initialState: ScrapbookFeature.State()) { ScrapbookFeature() })
    }
}
