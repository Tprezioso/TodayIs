//
//  TodayIsWatchWidget.swift
//  TodayIsWatchWidget
//

import SwiftUI
import WidgetKit

@main
struct TodayIsWatchWidgetBundle: WidgetBundle {
    var body: some Widget {
        TodayIsWatchWidget()
        CountdownWidget()
    }
}

/// Today's holiday on watch faces and in the Smart Stack.
struct TodayIsWatchWidget: Widget {
    // ComplicationController names this too, to replace the old complications.
    let kind = "TodayIsWatchWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: TodayIsTimelineProvider()) { entry in
            AccessoryHolidayView(holiday: entry.holidays.first)
                .widgetURL(URL(string: "todayis://today"))
                .containerBackground(.background, for: .widget)
        }
        .configurationDisplayName("Today Is....")
        .description("See today's holiday at a glance.")
        .supportedFamilies([.accessoryRectangular, .accessoryCircular, .accessoryCorner, .accessoryInline])
    }
}

private let previewEntries = [
    TodayIsTimelineEntry(date: Date(), holidays: HolidayStore.bundled.holidays(month: 12, day: 31, year: 2026)),
]

#Preview("Rectangular", as: .accessoryRectangular) { TodayIsWatchWidget() } timeline: { previewEntries[0] }
#Preview("Circular", as: .accessoryCircular) { TodayIsWatchWidget() } timeline: { previewEntries[0] }
#Preview("Corner", as: .accessoryCorner) { TodayIsWatchWidget() } timeline: { previewEntries[0] }
#Preview("Inline", as: .accessoryInline) { TodayIsWatchWidget() } timeline: { previewEntries[0] }
