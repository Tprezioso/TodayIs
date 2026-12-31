//
//  TipFeature.swift
//  TodayIs
//

import ComposableArchitecture
import StoreKit
import SwiftUI

/// A tip in the jar. Tips are a thank-you and don't unlock anything.
enum Tip: String, CaseIterable, Identifiable {
    case small = "com.Swifttom.TodayIs.BaseTip"
    case medium = "com.Swifttom.TodayIs.MediumTip"
    case large = "com.Swifttom.TodayIs.BigTip"

    var id: Self { self }

    var emoji: String {
        switch self {
        case .small: "☕️"
        case .medium: "🍩"
        case .large: "🎂"
        }
    }

    var name: String {
        switch self {
        case .small: "A Coffee"
        case .medium: "A Box of Donuts"
        case .large: "A Whole Cake"
        }
    }

    var note: String {
        switch self {
        case .small: "For National Coffee Day, or any morning."
        case .medium: "Enough to share. No promises."
        case .large: "Candles and all."
        }
    }
}

struct TipClient: Sendable {
    /// Prices in the person's own currency. Tips the App Store doesn't offer are left out.
    var prices: @Sendable () async throws -> [Tip: String]
    var give: @Sendable (Tip) async throws -> PlusClient.PurchaseResult
}

extension TipClient: DependencyKey {
    static let liveValue: TipClient = TipClient(
        prices: {
            let products = try await Product.products(for: Tip.allCases.map(\.rawValue))
            return products.reduce(into: [:]) { prices, product in
                if let tip = Tip(rawValue: product.id) { prices[tip] = product.displayPrice }
            }
        },
        give: { try await PlusPurchases.buy($0.rawValue) }
    )

    static let testValue: TipClient = TipClient(
        prices: { [.small: "$1.99", .medium: "$4.99", .large: "$9.99"] },
        give: { _ in .cancelled }
    )
    static let previewValue: TipClient = testValue
}

extension DependencyValues {
    var tipClient: TipClient {
        get { self[TipClient.self] }
        set { self[TipClient.self] = newValue }
    }
}

@Reducer
struct TipFeature {
    @ObservableState
    struct State: Equatable {
        var prices: [Tip: String] = [:]
        /// The tip being paid for right now.
        var giving: Tip?
        var thanks: Tip?
        var message: String?
    }

    enum Action {
        case task
        case pricesLoaded([Tip: String])
        case tipTapped(Tip)
        case finished(Tip, PlusClient.PurchaseResult?)
    }

    @Dependency(\.tipClient) var tipClient

    var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case .task:
                guard state.prices.isEmpty else { return .none }
                return .run { send in await send(.pricesLoaded((try? tipClient.prices()) ?? [:])) }

            case let .pricesLoaded(prices):
                state.prices = prices
                state.message = prices.isEmpty
                    ? "The App Store can't be reached right now. Please try again later." : nil
                return .none

            case let .tipTapped(tip):
                guard state.giving == nil else { return .none }
                state.giving = tip
                state.thanks = nil
                state.message = nil
                return .run { send in await send(.finished(tip, try? tipClient.give(tip))) }

            case let .finished(tip, result):
                state.giving = nil
                switch result {
                case .bought: state.thanks = tip
                case .pending: state.message = "Waiting for approval. Thank you for the thought!"
                case .cancelled: break
                case nil: state.message = "The tip didn't go through. You haven't been charged."
                }
                return .none
            }
        }
    }
}

struct TipView: View {
    let store: StoreOf<TipFeature>

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                VStack(spacing: 8) {
                    Text(store.thanks?.emoji ?? "🫙").font(.system(size: 72)).accessibilityHidden(true)
                    Text(store.thanks == nil ? "Enjoying Today Is?" : "Thank you!")
                        .font(.largeTitle).bold()
                    Text(store.thanks == nil
                         ? "This app is made by one person. A tip helps keep the holidays coming."
                         : "You just made it a holiday around here.")
                        .foregroundStyle(.secondary)
                }
                .multilineTextAlignment(.center)

                VStack(spacing: 12) {
                    ForEach(Tip.allCases.filter { store.prices[$0] != nil }) { tip in
                        Button { store.send(.tipTapped(tip)) } label: { row(tip) }
                            .buttonStyle(.plain)
                            .disabled(store.giving != nil)
                    }
                }

                if let message = store.message {
                    Text(message).font(.callout).multilineTextAlignment(.center)
                }
                Text("Tips are optional and don't unlock anything.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding()
            .frame(maxWidth: 600)
            .frame(maxWidth: .infinity)
        }
        .foregroundStyle(Color.primary)
        .navigationTitle("Tip Jar")
        .navigationBarTitleDisplayMode(.inline)
        .sensoryFeedback(.success, trigger: store.thanks) { $1 != nil }
        .task { await store.send(.task).finish() }
    }

    private func row(_ tip: Tip) -> some View {
        HStack(spacing: 14) {
            Text(tip.emoji).font(.largeTitle).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(tip.name).font(.headline)
                Text(tip.note).font(.subheadline).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Group {
                if store.giving == tip { ProgressView().tint(.white) }
                else { Text(store.prices[tip] ?? "") }
            }
            .font(.headline)
            .foregroundStyle(.white)
            .padding(.horizontal, 14)
            .frame(minWidth: 74, minHeight: 38)
            .background(Color.accentColor, in: .capsule)
        }
        .padding()
        .background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 10))
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    NavigationStack { TipView(store: Store(initialState: TipFeature.State()) { TipFeature() }) }.tint(.red)
}
