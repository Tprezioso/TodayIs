//
//  PlusClient.swift
//  TodayIs
//

import Dependencies
import Foundation
import StoreKit
#if os(iOS)
import UIKit
#endif

/// Today Is Plus: a one-time purchase.
struct PlusClient: Sendable {
    enum PurchaseResult: Equatable, Sendable { case bought, pending, cancelled }

    var isOwned: @Sendable () -> Bool
    var data: @Sendable () -> PlusData
    var update: @Sendable (_ change: (inout PlusData) -> Void) -> Void
    /// Emits when Plus or the data changes, here or on another device.
    var changes: @Sendable () -> AsyncStream<Void>
    /// The price in the person's own currency.
    var price: @Sendable () async throws -> String
    var purchase: @Sendable () async throws -> PurchaseResult
    /// Returns whether Plus was found.
    var restore: @Sendable () async throws -> Bool

    /// People can make this many holidays before buying Plus.
    static let freeCustomHolidays = 1

    func canAddCustomHoliday() -> Bool {
        isOwned() || data().activeCustoms.count < Self.freeCustomHolidays
    }
}

extension PlusClient: DependencyKey {
    static let liveValue: PlusClient = PlusClient(
        isOwned: { PlusStorage.shared.isOwned },
        data: { PlusStorage.shared.data },
        update: { PlusStorage.shared.update($0) },
        changes: {
            AsyncStream { continuation in
                let observer = NotificationCenter.default.addObserver(
                    forName: PlusStorage.didChange, object: nil, queue: nil
                ) { _ in continuation.yield() }
                nonisolated(unsafe) let token = observer
                continuation.onTermination = { _ in NotificationCenter.default.removeObserver(token) }
            }
        },
        price: { try await PlusPurchases.product().displayPrice },
        purchase: { try await PlusPurchases.purchase() },
        restore: {
            try await AppStore.sync()
            return await PlusPurchases.refresh()
        }
    )

    static let testValue: PlusClient = PlusClient(
        isOwned: { false },
        data: { PlusData() },
        update: { _ in },
        changes: { AsyncStream { $0.finish() } },
        price: { "$4.99" },
        purchase: { .cancelled },
        restore: { false }
    )
    static let previewValue: PlusClient = testValue
}

extension DependencyValues {
    var plusClient: PlusClient {
        get { self[PlusClient.self] }
        set { self[PlusClient.self] = newValue }
    }
}

enum PlusPurchases {
    static let productID = "com.Swifttom.TodayIs.Plus"

    struct Unavailable: Error {}

    /// Watches for purchases approved, refunded or made elsewhere. Call once at launch.
    static func start() {
        guard ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil else { return }
        Task.detached {
            await refresh()
            for await update in Transaction.updates {
                if case let .verified(transaction) = update { await transaction.finish() }
                await refresh()
            }
        }
    }

    static func product(_ productID: String = productID) async throws -> Product {
        guard let product = try await Product.products(for: [productID]).first else { throw Unavailable() }
        return product
    }

    @MainActor
    static func purchase() async throws -> PlusClient.PurchaseResult {
        let result = try await buy(productID)
        if result == .bought { PlusSync.shared.setOwned(true) }
        return result
    }

    /// Buys Plus or a tip. Only Plus unlocks anything.
    @MainActor
    static func buy(_ productID: String) async throws -> PlusClient.PurchaseResult {
#if os(iOS)
        // Apple's payment sheet has to know which window to appear in.
        let scenes = UIApplication.shared.connectedScenes
        guard let scene = scenes.first(where: { $0.activationState == .foregroundActive }) ?? scenes.first else {
            throw Unavailable()
        }
        switch try await product(productID).purchase(confirmIn: scene) {
        case let .success(.verified(transaction)):
            await transaction.finish()
            return .bought
        case .success(.unverified):
            throw Unavailable()
        case .pending:
            return .pending
        case .userCancelled:
            return .cancelled
        @unknown default:
            return .cancelled
        }
#else
        throw Unavailable()
#endif
    }

#if DEBUG
    /// Stands in for buying Plus on a device, where the local test store isn't available.
    static let testingKey = "isPlusUnlockedForTesting"
#endif

    /// Asks the App Store whether Plus is owned, including through Family Sharing.
    @discardableResult
    static func refresh() async -> Bool {
        var isOwned = false
        for await entitlement in Transaction.currentEntitlements {
            if case let .verified(transaction) = entitlement,
               transaction.productID == productID, transaction.revocationDate == nil {
                isOwned = true
            }
        }
#if DEBUG
        if UserDefaults.standard.bool(forKey: testingKey) { isOwned = true }
#endif
        await PlusSync.shared.setOwned(isOwned)
        return isOwned
    }
}
