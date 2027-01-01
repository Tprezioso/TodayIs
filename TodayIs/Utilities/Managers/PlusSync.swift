//
//  PlusSync.swift
//  TodayIs
//

import Foundation
import WidgetKit

/// Keeps people's own holidays and pins the same on every device, and tells the watch about Plus,
/// which is only sold on iPhone and iPad.
@MainActor
final class PlusSync {
    static let shared = PlusSync(cloud: NSUbiquitousKeyValueStore.default, storage: .shared)

    private let cloud: any CloudStore
    private let storage: PlusStorage
    private var hasStarted = false

    init(cloud: any CloudStore, storage: PlusStorage) {
        self.cloud = cloud
        self.storage = storage
    }

    func start() {
        guard !hasStarted, ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil else { return }
        hasStarted = true
        let center = NotificationCenter.default
        center.addObserver(
            forName: NSUbiquitousKeyValueStore.didChangeExternallyNotification, object: nil, queue: .main
        ) { _ in MainActor.assumeIsolated { PlusSync.shared.sync() } }
        center.addObserver(forName: PlusStorage.didChange, object: storage, queue: .main) { _ in
            MainActor.assumeIsolated {
                PlusSync.shared.sync()
                WidgetCenter.shared.reloadAllTimelines()
            }
        }
        sync()
    }

    func sync() {
        let remoteData = cloud.data(forKey: CloudKey.plusData)
        let remote = remoteData.flatMap { try? JSONDecoder().decode(PlusData.self, from: $0) }
        if let remote { storage.update { $0.merge(remote) } }

        let merged = storage.data
        // Leave a copy we can't read alone: a newer version of the app may have written it.
        if merged != (remote ?? PlusData()), remoteData == nil || remote != nil {
            cloud.set(try? JSONEncoder().encode(merged), forKey: CloudKey.plusData)
        }
#if os(watchOS)
        storage.setOwned(cloud.data(forKey: CloudKey.plusOwned) != nil)
#endif
    }

    /// The App Store's answer, from iPhone or iPad.
    func setOwned(_ isOwned: Bool) {
        let wasOwned = storage.isOwned
        storage.setOwned(isOwned)
        if isOwned {
            if cloud.data(forKey: CloudKey.plusOwned) == nil { cloud.set(Data([1]), forKey: CloudKey.plusOwned) }
        } else if wasOwned {
            // Refunded. A device that never had Plus mustn't clear it for the others.
            cloud.removeObject(forKey: CloudKey.plusOwned)
        }
    }
}
