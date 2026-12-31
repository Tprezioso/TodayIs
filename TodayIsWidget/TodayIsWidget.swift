//
//  TodayIsWidget.swift
//  TodayIsWidget
//
//  Created by Thomas Prezioso Jr on 6/22/21.
//

import WidgetKit
import SwiftUI
import Intents

struct TodayIsWidgetEntryView : View {
    var entry: TodayIsTimelineProvider.Entry
    @Environment(\.widgetFamily) var widgetFamily
    
    var body: some View {
        ZStack {

            switch widgetFamily {
            case .systemSmall:
                VStack(alignment: .leading, spacing: 10) {
                    Text("\(entry.date.formatted(.dateTime.month(.abbreviated).day(.defaultDigits).year(.defaultDigits)))")
                        .font(.subheadline)
                        .bold()

                    Text(entry.holidays.first.map { "\($0.emoji) \($0.name)" } ?? "Any excuse to celebrate!")
                        .bold()
                        .lineLimit(4)
                        .minimumScaleFactor(0.7)
                        .padding(12)
                        .overlay(
                            RoundedRectangle(cornerRadius: 20)
                                .stroke(.red, lineWidth: 5)

                        )
                }

            case .systemMedium:
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(entry.date.formatted(.dateTime.month(.abbreviated).day(.defaultDigits).year(.defaultDigits)))")
                        .font(.subheadline)
                        .bold()
                    ForEach(entry.holidays.prefix(3), id: \.self) { index in
                        Text("\(index.emoji) \(index.name)")
                            .lineLimit(1)
                            .bold()
                            .padding(.horizontal)
                            .padding(.vertical, 3)
                            .overlay(
                                RoundedRectangle(cornerRadius: 20)
                                    .stroke(.red, lineWidth: 2)

                            )
                    }
                }
                
            default:
                AccessoryHolidayView(holiday: entry.holidays.first)
            }
        }
        .widgetURL(URL(string: "todayis://today"))
    }
}

@main
struct TodayIsWidget: Widget {
    let kind: String = "TodayIsWidget"
    
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: TodayIsTimelineProvider()) { entry in
            TodayIsWidgetEntryView(entry: entry)
                .containerBackground(.background, for: .widget)
        }
        .configurationDisplayName("Today Is....")
        .description("See today's holidays at a glance.")
        .supportedFamilies([
            .systemSmall, .systemMedium,
            .accessoryRectangular, .accessoryCircular, .accessoryInline,
        ])
    }
}

private let previewEntries = [
    TodayIsTimelineEntry(date: Date(), holidays: HolidayStore.bundled.holidays(month: 12, day: 31, year: 2026)),
    // The longest name in the file.
    TodayIsTimelineEntry(
        date: Date(),
        holidays: HolidayStore.bundled.holidays.filter { $0.id.hasPrefix("sneak-some-zucchini") }
    ),
]

#Preview("Rectangular", as: .accessoryRectangular) { TodayIsWidget() } timeline: {
    previewEntries[0]
    previewEntries[1]
}

#Preview("Circular", as: .accessoryCircular) { TodayIsWidget() } timeline: { previewEntries[0] }

#Preview("Inline", as: .accessoryInline) { TodayIsWidget() } timeline: { previewEntries[0] }

#Preview("Small", as: .systemSmall) { TodayIsWidget() } timeline: {
    previewEntries[0]
    previewEntries[1]
}

#Preview("Medium", as: .systemMedium) { TodayIsWidget() } timeline: { previewEntries[0] }
