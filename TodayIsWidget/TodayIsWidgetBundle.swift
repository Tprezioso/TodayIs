//
//  TodayIsWidgetBundle.swift
//  TodayIsWidget
//

import SwiftUI
import WidgetKit

@main
struct TodayIsWidgetBundle: WidgetBundle {
    var body: some Widget {
        TodayIsWidget()
        CountdownWidget()
    }
}
