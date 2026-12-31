//
//  TodayIsWidget.swift
//  TodayIsWidget
//
//  Created by Thomas Prezioso Jr on 6/22/21.
//

import WidgetKit
import SwiftUI
import Intents

struct TodayIsTimelineProvider: TimelineProvider {
    func placeholder(in context: Context) -> TodayIsTimelineEntry {
        TodayIsTimelineEntry(date: Date(), holidays: Holiday.samples)
    }

    func getSnapshot(in context: Context, completion: @escaping (TodayIsTimelineEntry) -> ()) {
        completion(entry(for: Date()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> ()) {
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
                        .padding()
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
                    ForEach(entry.holidays.prefix(4), id: \.self) { index in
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
                
            case .systemLarge, .systemExtraLarge, .accessoryCircular, .accessoryRectangular, .accessoryInline: 
                EmptyView()

            @unknown default:
                VStack(alignment: .leading, spacing: 10) {
                    Text("\(entry.date.formatted(.dateTime.month(.abbreviated).day(.defaultDigits).year(.defaultDigits)))")
                        .font(.subheadline)
                        .bold()

                    Text(entry.holidays.first.map { "\($0.emoji) \($0.name)" } ?? "Any excuse to celebrate!")
                        .bold()
                        .padding()
                        .overlay(
                            RoundedRectangle(cornerRadius: 20)
                                .stroke(.red, lineWidth: 5)

                        )
                }
            }
        }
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
        .description("This is will show the national holidays for today.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct TodayIsWidget_Previews: PreviewProvider {
    static var previews: some View {
        TodayIsWidgetEntryView(entry: TodayIsTimelineEntry(date: Date(), holidays: Holiday.samples))
            .previewContext(WidgetPreviewContext(family: .systemSmall))
    }
}
