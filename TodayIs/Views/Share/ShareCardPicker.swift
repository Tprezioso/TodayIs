//
//  ShareCardPicker.swift
//  TodayIs
//

import ComposableArchitecture
import SwiftUI

extension SharedKey where Self == AppStorageKey<ShareCardStyle>.Default {
    /// The style used last time.
    static var shareCardStyle: Self { Self[.appStorage("shareCardStyle"), default: .classic] }
}

/// Previews the card in each style before sharing it.
struct ShareCardPicker: View {
    let holiday: Holiday
    let date: Date

    @Shared(.shareCardStyle) private var savedStyle
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let styles = ShareCardStyle.available(for: holiday)
        let style = styles.contains(savedStyle) ? savedStyle : .classic
        let card = ShareCard(holiday: holiday, date: date, style: style)

        NavigationStack {
            VStack(spacing: 20) {
                GeometryReader { proxy in
                    ScaledCard(card: card, width: min(proxy.size.width, proxy.size.height * 0.8))
                        .clipShape(.rect(cornerRadius: 16))
                        .shadow(color: .black.opacity(0.2), radius: 12, y: 6)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .padding(.horizontal, 32)
                .accessibilityElement(children: .combine)

                HStack(spacing: 14) {
                    ForEach(styles) { option in
                        Button {
                            withAnimation { $savedStyle.withLock { $0 = option } }
                        } label: {
                            VStack(spacing: 6) {
                                ScaledCard(card: ShareCard(holiday: holiday, date: date, style: option), width: 64)
                                    .clipShape(.rect(cornerRadius: 8))
                                    .padding(3)
                                    .overlay {
                                        RoundedRectangle(cornerRadius: 11)
                                            .strokeBorder(option == style ? Color.accentColor : .clear, lineWidth: 3)
                                    }
                                    .accessibilityHidden(true)
                                Text(option.title)
                                    .font(.caption)
                                    .fontWeight(option == style ? .bold : .regular)
                            }
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(option == style ? .isSelected : [])
                    }
                }

                ShareLink(item: card, preview: SharePreview("\(holiday.emoji) \(holiday.name)", image: card)) {
                    Label("Share", systemImage: "square.and.arrow.up")
                        .font(.headline)
                        .frame(maxWidth: .infinity, minHeight: 50)
                        .foregroundStyle(.white)
                        .background(Color.accentColor, in: .rect(cornerRadius: 10))
                }
                .padding(.horizontal)
            }
            .padding(.vertical)
            .foregroundStyle(Color.primary)
            .navigationTitle("Pick a Style")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }
}

private struct ScaledCard: View {
    let card: ShareCard
    let width: CGFloat

    var body: some View {
        let scale = max(width, 1) / ShareCard.size.width
        ShareCardView(card: card)
            .scaleEffect(scale, anchor: .topLeading)
            .frame(width: ShareCard.size.width * scale, height: ShareCard.size.height * scale, alignment: .topLeading)
            // The poster's rays reach past its edges, and would take its neighbours' taps.
            .allowsHitTesting(false)
    }
}

#Preview {
    ShareCardPicker(holiday: Holiday.samples[0], date: .now)
}
