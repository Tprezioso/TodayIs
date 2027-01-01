//
//  TodayIsApp.swift
//  TodayIs
//
//  Created by Thomas Prezioso Jr on 3/8/21.
//

import SwiftUI

@main
struct TodayIsApp: App {
    init() {
        ReminderTapDelegate.shared.install()
        ScrapbookSync.shared.start()
        PlusSync.shared.start()
        PlusPurchases.start()
    }
    
    var body: some Scene {
        WindowGroup {
            TabBarFeatureView(store: .init(initialState: .init()) {
                TabBarFeature()
            })
        }
    }
}


