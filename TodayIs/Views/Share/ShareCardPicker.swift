//
//  ShareCardPicker.swift
//  TodayIs
//

import ComposableArchitecture
import SwiftUI

/// Previews the card in each style before sharing it.
struct ShareCardPicker: View {
    let holiday: Holiday
    let date: Date

    @Shared(.shareCardStyle) private var savedStyle
    @Environment(\.dismiss) private var dismiss
    @Dependency(\.plusClient) private var plusClient
    @State private var isOwned = false
    @State private var isPlusPresented = false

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

                ScrollView(.horizontal) {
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
                                            .overlay(alignment: .topTrailing) {
                                        if option.isPlus && !isOwned {
                                            Image(systemName: "lock.fill")
                                                .font(.caption2)
                                                .foregroundStyle(.white)
                                                .padding(5)
                                                .background(Color.accentColor, in: .circle)
                                        }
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
                    .padding(.horizontal)
                }
                .scrollIndicators(.hidden)
                .fixedSize(horizontal: false, vertical: true)

                Group {
                    if style.isPlus && !isOwned {
                        Button { isPlusPresented = true } label: {
                            Label("Unlock with Plus", systemImage: "lock.open.fill")
                                .font(.headline)
                                .frame(maxWidth: .infinity, minHeight: 50)
                                .foregroundStyle(.white)
                                .background(Color.accentColor, in: .rect(cornerRadius: 10))
                        }
                        .buttonStyle(.plain)
                    } else {
                        ShareLink(item: card, preview: SharePreview("\(holiday.emoji) \(holiday.name)", image: card)) {
                            Label("Share", systemImage: "square.and.arrow.up")
                                .font(.headline)
                                .frame(maxWidth: .infinity, minHeight: 50)
                                .foregroundStyle(.white)
                                .background(Color.accentColor, in: .rect(cornerRadius: 10))
                        }
                    }
                }
                .padding(.horizontal)
            }
            .padding(.vertical)
            .foregroundStyle(Color.primary)
            .onAppear { isOwned = plusClient.isOwned() }
            .sheet(isPresented: $isPlusPresented) {
                isOwned = plusClient.isOwned()
            } content: {
                PlusSheet()
            }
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

#Preview {
    ShareCardPicker(holiday: Holiday.samples[0], date: .now)
}
