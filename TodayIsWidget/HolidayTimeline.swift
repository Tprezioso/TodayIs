//
//  HolidayTimeline.swift
//  TodayIsWidget
//

import SwiftUI
import WidgetKit

struct TodayIsTimelineProvider: TimelineProvider {
    func placeholder(in context: Context) -> TodayIsTimelineEntry {
        TodayIsTimelineEntry(date: Date(), holidays: Holiday.samples)
    }

    func getSnapshot(in context: Context, completion: @escaping (TodayIsTimelineEntry) -> ()) {
        completion(entry(for: Date()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TodayIsTimelineEntry>) -> ()) {
        // One entry a day for a week, each starting at midnight.
        let today = Calendar.current.startOfDay(for: Date())
        let entries = (0..<7)
            .compactMap { Calendar.current.date(byAdding: .day, value: $0, to: today) }
            .map(entry(for:))
        completion(Timeline(entries: entries, policy: .atEnd))
    }

    private func entry(for date: Date) -> TodayIsTimelineEntry {
        TodayIsTimelineEntry(date: date, holidays: HolidayStore.bundled.holidays(on: date))
    }
}

struct TodayIsTimelineEntry: TimelineEntry {
    let date: Date
    let holidays: [Holiday]
}

/// The small shapes, shared by the iPhone Lock Screen and watch faces.
struct AccessoryHolidayView: View {
    let holiday: Holiday?
    @Environment(\.widgetFamily) private var widgetFamily

    var body: some View {
        switch widgetFamily {
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 1) {
                Text("\(holiday?.emoji ?? "🎉") Today Is")
                    .font(.caption)
                    .bold()
                    .widgetAccentable()
                Text(holiday?.name ?? "Any excuse to celebrate!")
                    .font(.headline)
                    .lineLimit(2)
                    .minimumScaleFactor(0.75)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                Text(holiday?.emoji ?? "🎉")
                    .font(.system(size: 34))
            }
            .accessibilityElement()
            .accessibilityLabel(holiday?.name ?? "Any excuse to celebrate!")

        case .accessoryInline:
            Text(holiday.map { "\($0.emoji) \($0.name)" } ?? "Any excuse to celebrate!")

#if os(watchOS)
        case .accessoryCorner:
            Text(holiday?.emoji ?? "🎉")
                .font(.system(size: 30))
                .widgetLabel(holiday?.name ?? "Any excuse to celebrate!")
#endif

        default:
            EmptyView()
        }
    }
}
