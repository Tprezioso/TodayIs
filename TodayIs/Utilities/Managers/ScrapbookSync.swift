//
//  ScrapbookSync.swift
//  TodayIs
//

import Combine
import ComposableArchitecture
import Foundation

/// The history of every stamp. Removed ones are remembered too, so a copy on another device
/// can't bring them back.
struct ScrapbookLog: Codable, Equatable {
    struct Entry: Codable, Equatable {
        var stamp: Celebration
        var isRemoved: Bool
        var changedAt: Date
    }

    var entries: [Celebration.ID: Entry] = [:]

    /// Notes what was stamped or removed on this device.
    mutating func record(from old: [Celebration], to new: [Celebration], now: Date) {
        let newIDs = Set(new.map(\.id))
        let oldIDs = Set(old.map(\.id))
        for stamp in new {
            let entry = entries[stamp.id]
            // Stamps from before syncing existed have no entry yet.
            if entry == nil || (entry?.isRemoved == true && !oldIDs.contains(stamp.id)) {
                entries[stamp.id] = Entry(stamp: stamp, isRemoved: false, changedAt: now)
            }
        }
        for stamp in old where !newIDs.contains(stamp.id) {
            entries[stamp.id] = Entry(stamp: stamp, isRemoved: true, changedAt: now)
        }
    }

    /// The latest change to each stamp wins, whichever device made it.
    mutating func merge(_ other: ScrapbookLog) {
        entries.merge(other.entries) { mine, theirs in
            if mine.changedAt != theirs.changedAt { return mine.changedAt > theirs.changedAt ? mine : theirs }
            return mine.isRemoved ? mine : theirs
        }
    }

    /// Oldest first, as the scrapbook expects.
    var stamps: [Celebration] {
        entries.values.filter { !$0.isRemoved }.sorted {
            let (a, b) = ($0.stamp, $1.stamp)
            if (a.year, a.month, a.day) != (b.year, b.month, b.day) {
                return (a.year, a.month, a.day) < (b.year, b.month, b.day)
            }
            return $0.changedAt != $1.changedAt ? $0.changedAt < $1.changedAt : a.id < b.id
        }
        .map(\.stamp)
    }
}

/// Keeps the scrapbook the same in the iPhone and watch apps.
@MainActor
final class ScrapbookSync {
    static let shared = ScrapbookSync(cloud: NSUbiquitousKeyValueStore.default, defaults: .standard)
    static let logKey = "scrapbookLog"

    @Shared(.celebrations) private var celebrations
    private let cloud: any CloudStore
    private let defaults: UserDefaults
    private var lastSeen: [Celebration]
    private var subscriptions: Set<AnyCancellable> = []

    init(cloud: any CloudStore, defaults: UserDefaults) {
        self.cloud = cloud
        self.defaults = defaults
        lastSeen = []
        lastSeen = celebrations
    }

    func start() {
        guard !isTesting, subscriptions.isEmpty else { return }
        NotificationCenter.default
            .publisher(for: NSUbiquitousKeyValueStore.didChangeExternallyNotification)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in MainActor.assumeIsolated { self?.sync() } }
            .store(in: &subscriptions)
        $celebrations.publisher
            .dropFirst()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in MainActor.assumeIsolated { self?.sync() } }
            .store(in: &subscriptions)
        NSUbiquitousKeyValueStore.default.synchronize()
        sync()
    }

    func sync(now: Date = Date()) {
        let saved = decode(defaults.data(forKey: Self.logKey)) ?? ScrapbookLog()
        var log = saved
        log.record(from: lastSeen, to: celebrations, now: now)

        let remoteData = cloud.data(forKey: CloudKey.scrapbook)
        let remote = decode(remoteData)
        if let remote { log.merge(remote) }

        if log != saved { defaults.set(try? JSONEncoder().encode(log), forKey: Self.logKey) }
        // Leave a copy we can't read alone: a newer version of the app may have written it.
        if log != remote, remoteData == nil || remote != nil {
            cloud.set(try? JSONEncoder().encode(log), forKey: CloudKey.scrapbook)
        }

        let stamps = log.stamps
        lastSeen = stamps
        if stamps != celebrations { $celebrations.withLock { $0 = stamps } }
    }

    private func decode(_ data: Data?) -> ScrapbookLog? {
        data.flatMap { try? JSONDecoder().decode(ScrapbookLog.self, from: $0) }
    }
}
