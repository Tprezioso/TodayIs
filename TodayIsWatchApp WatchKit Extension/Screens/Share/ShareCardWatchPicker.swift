//
//  ShareCardWatchPicker.swift
//  TodayIsWatchApp WatchKit Extension
//

import ComposableArchitecture
import SwiftUI

/// Swipe between the card styles, then share the one on screen.
struct ShareCardWatchPicker: View {
    let holiday: Holiday
    let date: Date

    @Shared(.shareCardStyle) private var savedStyle
    @Dependency(\.plusClient) private var plusClient

    var body: some View {
        // Plus is bought on the iPhone, so the watch only shows what can be used.
        let isOwned = plusClient.isOwned()
        let styles = ShareCardStyle.available(for: holiday).filter { isOwned || !$0.isPlus }
        let style = styles.contains(savedStyle) ? savedStyle : .classic
        let card = ShareCard(holiday: holiday, date: date, style: style)

        NavigationStack {
            VStack(spacing: 6) {
                TabView(selection: Binding(get: { style }, set: { new in $savedStyle.withLock { $0 = new } })) {
                    ForEach(styles) { option in
                        GeometryReader { proxy in
                            ScaledCard(
                                card: ShareCard(holiday: holiday, date: date, style: option),
                                width: min(proxy.size.width, proxy.size.height * 0.8)
                            )
                            .clipShape(.rect(cornerRadius: 8))
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(option.title) card")
                        .tag(option)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))

                ShareLink(item: card, preview: SharePreview("\(holiday.emoji) \(holiday.name)", image: card)) {
                    Label("Share", systemImage: "square.and.arrow.up")
                }
                .buttonStyle(.borderedProminent)
                .tint(.accentColor)
            }
            .navigationTitle(style.title)
        }
    }
}

#Preview {
    ShareCardWatchPicker(holiday: Holiday.samples[0], date: .now)
}
