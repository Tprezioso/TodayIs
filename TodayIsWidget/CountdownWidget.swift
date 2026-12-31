//
//  CountdownWidget.swift
//  TodayIsWidget
//

import SwiftUI
import WidgetKit

struct CountdownEntry: TimelineEntry {
    struct Item: Hashable {
        var name: String
        var emoji: String
        var days: Int

        var daysText: String { days == 0 ? "Today!" : days == 1 ? "Tomorrow" : "\(days) days" }
    }

    let date: Date
    var isOwned = true
    var items: [Item]

    static let sample = CountdownEntry(date: .now, items: [
        Item(name: "Dad's Chili Day", emoji: "🌶️", days: 12),
        Item(name: "National Donut Day", emoji: "🍩", days: 40),
        Item(name: "Halloween", emoji: "🎃", days: 98),
    ])

    init(date: Date, isOwned: Bool = true, items: [Item]) {
        self.date = date
        self.isOwned = isOwned
        self.items = items
    }

    static func next(on date: Date, isOwned: Bool, data: PlusData, calendar: Calendar) -> CountdownEntry {
        let today = calendar.startOfDay(for: date)
        return CountdownEntry(
            date: date,
            isOwned: isOwned,
            items: data.countdowns(from: date, calendar: calendar, store: .with(data)).prefix(3).map {
                Item(
                    name: $0.holiday.name,
                    emoji: $0.holiday.emoji,
                    days: calendar.dateComponents([.day], from: today, to: $0.date).day ?? 0
                )
            }
        )
    }
}

struct CountdownProvider: TimelineProvider {
    func placeholder(in context: Context) -> CountdownEntry { .sample }

    func getSnapshot(in context: Context, completion: @escaping (CountdownEntry) -> Void) {
        let entry = entry(for: .now)
        // The widget gallery shows what it could look like.
        completion(context.isPreview && entry.items.isEmpty ? .sample : entry)
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<CountdownEntry>) -> Void) {
        // One entry a day for a week, each starting at midnight.
        let calendar = gregorian
        let today = calendar.startOfDay(for: .now)
        let entries = (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: today) }.map(entry(for:))
        completion(Timeline(entries: entries, policy: .atEnd))
    }

    private var gregorian: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        return calendar
    }

    private func entry(for date: Date) -> CountdownEntry {
        .next(
            on: date, isOwned: PlusStorage.shared.isOwned, data: PlusStorage.shared.data, calendar: gregorian
        )
    }
}

struct CountdownWidget: Widget {
    private var families: [WidgetFamily] {
#if os(watchOS)
        [.accessoryRectangular, .accessoryCircular, .accessoryCorner, .accessoryInline]
#else
        [.systemSmall, .systemMedium, .accessoryRectangular, .accessoryCircular, .accessoryInline]
#endif
    }

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "TodayIsCountdown", provider: CountdownProvider()) { entry in
            CountdownView(entry: entry)
                .widgetURL(URL(string: "todayis://today"))
                .containerBackground(.background, for: .widget)
        }
        .configurationDisplayName("Countdown")
        .description("Count down to the holidays you pick. Part of Today Is Plus.")
        .supportedFamilies(families)
    }
}

struct CountdownView: View {
    let entry: CountdownEntry
    @Environment(\.widgetFamily) private var family

    private var hint: String {
        entry.isOwned ? "Open a holiday and tap Count Down" : "Count down with Today Is Plus"
    }

    var body: some View {
        if entry.isOwned, let next = entry.items.first {
            content(next)
        } else {
            switch family {
            case .accessoryCircular: Image(systemName: "hourglass").font(.title2).accessibilityLabel(hint)
#if os(watchOS)
            case .accessoryCorner: Image(systemName: "hourglass").widgetLabel("Count Down")
#endif
            case .accessoryInline: Text("Pick a countdown")
            default:
                Label(hint, systemImage: "hourglass").font(.caption).frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    @ViewBuilder
    private func content(_ next: CountdownEntry.Item) -> some View {
        switch family {
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 1) {
                Text("\(next.emoji) \(next.daysText)").font(.headline).widgetAccentable()
                Text(next.name).font(.subheadline).lineLimit(2).minimumScaleFactor(0.75)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                VStack(spacing: -2) {
                    Text(next.emoji).font(.system(size: 17))
                    Text("\(next.days)").font(.system(size: 20, weight: .bold, design: .rounded)).minimumScaleFactor(0.6)
                }
                .padding(4)
            }
            .accessibilityElement()
            .accessibilityLabel("\(next.name), \(next.daysText)")

        case .accessoryInline:
            Text("\(next.emoji) \(next.name): \(next.daysText)")

#if os(watchOS)
        case .accessoryCorner:
            Text(next.emoji).font(.system(size: 28)).widgetLabel("\(next.daysText) · \(next.name)")
#else
        case .systemMedium:
            VStack(alignment: .leading, spacing: 10) {
                ForEach(entry.items, id: \.self) { item in
                    HStack {
                        Text(item.emoji).font(.title2)
                        Text(item.name).bold().lineLimit(1).minimumScaleFactor(0.8)
                        Spacer()
                        Text(item.daysText).font(.subheadline).bold().foregroundStyle(.red)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)

        case .systemSmall:
            VStack(alignment: .leading, spacing: 2) {
                Text(next.emoji).font(.system(size: 34))
                Spacer(minLength: 0)
                if next.days > 1 {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text("\(next.days)").font(.system(size: 40, weight: .bold, design: .rounded))
                        Text("days").font(.headline)
                    }
                    .foregroundStyle(.red)
                } else {
                    Text(next.daysText).font(.title2).bold().foregroundStyle(.red)
                }
                Text(next.name).font(.subheadline).bold().lineLimit(2).minimumScaleFactor(0.75)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
#endif

        default:
            EmptyView()
        }
    }
}

#if os(iOS)
#Preview("Small", as: .systemSmall) { CountdownWidget() } timeline: { CountdownEntry.sample }
#Preview("Medium", as: .systemMedium) { CountdownWidget() } timeline: { CountdownEntry.sample }
#endif
#Preview("Rectangular", as: .accessoryRectangular) { CountdownWidget() } timeline: { CountdownEntry.sample }
#Preview("Circular", as: .accessoryCircular) { CountdownWidget() } timeline: { CountdownEntry.sample }
