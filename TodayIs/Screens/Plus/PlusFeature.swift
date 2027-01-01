//
//  PlusFeature.swift
//  TodayIs
//

import ComposableArchitecture
import SwiftUI

@Reducer
struct PlusFeature {
    @ObservableState
    struct State: Equatable {
        var isOwned = false
        var price: String?
        var isWorking = false
        var message: String?
    }

    enum Action {
        case task
        case priceLoaded(String?)
        case buyTapped
        case purchaseFinished(PlusClient.PurchaseResult?)
        case restoreTapped
        case ownershipChanged
        /// Nil means it couldn't be checked.
        case restoreFinished(Bool?)
    }

    @Dependency(\.plusClient) var plusClient

    var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case .task:
                state.isOwned = plusClient.isOwned()
                guard !state.isOwned, state.price == nil else { return .none }
                return .run { send in await send(.priceLoaded(try? plusClient.price())) }

            case let .priceLoaded(price):
                state.price = price
                state.message = price == nil ? "The App Store can't be reached right now. Please try again later." : nil
                return .none

            case .buyTapped:
                guard !state.isWorking else { return .none }
                state.isWorking = true
                state.message = nil
                return .run { send in await send(.purchaseFinished(try? plusClient.purchase())) }

            case let .purchaseFinished(result):
                state.isWorking = false
                switch result {
                case .bought: state.isOwned = true
                case .pending: state.message = "Waiting for approval. Plus turns on by itself once it's approved."
                case .cancelled: break
                case nil: state.message = "The purchase didn't go through. You haven't been charged."
                }
                return .none

            case .ownershipChanged:
                state.isOwned = plusClient.isOwned()
                return .none

            case .restoreTapped:
                guard !state.isWorking else { return .none }
                state.isWorking = true
                state.message = nil
                return .run { send in await send(.restoreFinished(try? plusClient.restore())) }

            case let .restoreFinished(isOwned):
                state.isWorking = false
                state.isOwned = isOwned ?? state.isOwned
                if isOwned == false { state.message = "No earlier purchase was found for this Apple Account." }
                return .none
            }
        }
    }
}

struct PlusView: View {
    let store: StoreOf<PlusFeature>
#if DEBUG
    @AppStorage(PlusPurchases.testingKey) private var isUnlockedForTesting = false
#endif

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                VStack(spacing: 8) {
                    Text("🎉").font(.system(size: 72)).accessibilityHidden(true)
                    Text("Make every day yours")
                        .font(.largeTitle).bold()
                        .multilineTextAlignment(.center)
                    Text("Add your own holidays, count down to them, and never miss one.")
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }

                VStack(alignment: .leading, spacing: 18) {
                    row("birthday.cake.fill", "Your Own Holidays", "Birthdays, anniversaries, Dad's Chili Day. Add as many as you like.")
                    row("hourglass", "Countdowns", "See the days tick down on your Home Screen, Lock Screen and Apple Watch.")
                    row("bell.badge.fill", "Heads-Up Reminders", "Hear about a holiday ahead of time, while you can still buy the donuts.")
                    row("rectangle.portrait.on.rectangle.portrait.fill", "Four More Card Styles", "Neon, Postcard, Comic and Chalkboard.")
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
                .background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 10))

                if store.isOwned {
                    Label("You have Plus. Thank you!", systemImage: "checkmark.seal.fill")
                        .font(.headline)
                        .foregroundStyle(Color.accentColor)
                } else {
                    VStack(spacing: 14) {
                        Button { store.send(.buyTapped) } label: {
                            Group {
                                if store.isWorking { ProgressView().tint(.white) }
                                else { Text(store.price.map { "Get Plus for \($0)" } ?? "Get Plus") }
                            }
                            .font(.headline)
                            .frame(maxWidth: .infinity, minHeight: 50)
                            .foregroundStyle(.white)
                            .background(Color.accentColor, in: .rect(cornerRadius: 10))
                        }
                        .buttonStyle(.plain)
                        .disabled(store.price == nil || store.isWorking)
                        .opacity(store.price == nil ? 0.5 : 1)
                        Text("One payment. No subscription. Works with Family Sharing.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                        Button("Restore Purchases") { store.send(.restoreTapped) }
                            .disabled(store.isWorking)
                    }
                }
                if let message = store.message {
                    Text(message).font(.callout).multilineTextAlignment(.center)
                }
#if DEBUG
                Toggle("Unlock for Testing", isOn: $isUnlockedForTesting)
                    .onChange(of: isUnlockedForTesting) {
                        Task {
                            await PlusPurchases.refresh()
                            store.send(.ownershipChanged)
                        }
                    }
#endif
            }
            .padding()
            .frame(maxWidth: 600)
            .frame(maxWidth: .infinity)
        }
        .foregroundStyle(Color.primary)
        .navigationTitle("Today Is Plus")
        .navigationBarTitleDisplayMode(.inline)
        .task { await store.send(.task).finish() }
    }

    private func row(_ image: String, _ title: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: image)
                .font(.title2)
                .foregroundStyle(Color.accentColor)
                .frame(width: 34)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(text).font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// The Plus screen as a sheet, for when someone taps a Plus feature.
struct PlusSheet: View {
    @State private var store = Store(initialState: PlusFeature.State()) { PlusFeature() }
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            PlusView(store: store)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
                }
        }
        .tint(.red)
    }
}

#Preview { PlusSheet() }
