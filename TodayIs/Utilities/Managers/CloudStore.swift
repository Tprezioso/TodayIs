//
//  CloudStore.swift
//  TodayIs
//

import Foundation

/// The small iCloud storage that the iPhone and watch apps share. They're separate apps, so this
/// works because both name the same store in their entitlements. Without iCloud, each app simply
/// keeps to itself.
protocol CloudStore: AnyObject {
    func data(forKey key: String) -> Data?
    func set(_ data: Data?, forKey key: String)
    func removeObject(forKey key: String)
}

extension NSUbiquitousKeyValueStore: CloudStore {}

enum CloudKey {
    static let scrapbook = "scrapbook"
    static let phoneReminder = "phoneReminder"
    static let plusData = "plusData"
    static let plusOwned = "plusOwned"
}
