//
//  ReviewClient.swift
//  TodayIs
//

import ComposableArchitecture
#if os(iOS)
import StoreKit
import UIKit
#endif

/// Asks for an App Store rating. iOS decides whether the question really appears.
struct ReviewClient: Sendable {
    var request: @Sendable () async -> Void

    /// Enough stamps to know whether someone likes the app.
    static let stampsNeeded = 3
}

extension ReviewClient: DependencyKey {
#if os(iOS)
    static let liveValue: ReviewClient = ReviewClient {
        await MainActor.run {
            let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            guard let scene = scenes.first(where: { $0.activationState == .foregroundActive }) else { return }
            AppStore.requestReview(in: scene)
        }
    }
#else
    // Apps on Apple Watch can't ask for a rating.
    static let liveValue: ReviewClient = ReviewClient {}
#endif

    static let previewValue: ReviewClient = ReviewClient {}
    static let testValue: ReviewClient = ReviewClient { reportIssue("ReviewClient.request was not expected") }
}

extension DependencyValues {
    var reviewClient: ReviewClient {
        get { self[ReviewClient.self] }
        set { self[ReviewClient.self] = newValue }
    }
}

extension SharedKey where Self == AppStorageKey<Bool>.Default {
    static var hasAskedForReview: Self { Self[.appStorage("hasAskedForReview"), default: false] }
}
