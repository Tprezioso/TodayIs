//
//  ShareCard.swift
//  TodayIs
//

import SwiftUI
import UniformTypeIdentifiers

/// The picture people send when they share a holiday.
struct ShareCardView: View {
    static let size = CGSize(width: 360, height: 450)

    let holiday: Holiday
    let year: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(dateText)
                Spacer()
                Text("Today Is....")
            }
            .font(.system(size: 15, weight: .semibold))
            .opacity(0.85)

            Text(holiday.emoji)
                .font(.system(size: 120))
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            Text(holiday.name)
                .font(.system(size: 30, weight: .heavy, design: .rounded))
                .lineLimit(3)
                .minimumScaleFactor(0.6)
            Text(holiday.description)
                .font(.system(size: 17, weight: .medium))
                .lineLimit(4)
                .minimumScaleFactor(0.7)

            VStack(alignment: .leading, spacing: 3) {
                Text(holiday.celebrationTitle)
                    .font(.system(size: 13, weight: .bold))
                    .opacity(0.85)
                Text(holiday.celebration)
                    .font(.system(size: 15, weight: .medium))
                    .lineLimit(3)
                    .minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(.white.opacity(0.18), in: .rect(cornerRadius: 12))
        }
        .foregroundStyle(.white)
        .padding(24)
        .frame(width: Self.size.width, height: Self.size.height)
        .background(holiday.gradient)
        // The picture should look the same whatever the sender's text size is.
        .dynamicTypeSize(.large)
    }

    var dateText: String {
        guard let date = holiday.date.monthAndDay(in: year) else { return "" }
        var calendar = Calendar(identifier: .gregorian)
        // The holidays are written in English, so the month is too.
        calendar.locale = Locale(identifier: "en_US")
        return "\(calendar.monthSymbols[date.month - 1]) \(date.day)"
    }
}

/// Renders the card only when someone picks where to share it.
struct ShareCard: Transferable {
    let holiday: Holiday
    let year: Int

    init(holiday: Holiday, year: Int = Calendar(identifier: .gregorian).component(.year, from: Date())) {
        self.holiday = holiday
        self.year = year
    }

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .png) { card in
            guard let data = await card.image()?.pngData() else { throw CocoaError(.fileWriteUnknown) }
            return data
        }
        .suggestedFileName { "\($0.holiday.name).png" }
    }

    /// 1080 by 1350 pixels.
    @MainActor
    func image() -> UIImage? {
        let renderer = ImageRenderer(content: ShareCardView(holiday: holiday, year: year))
        renderer.scale = 3
        renderer.isOpaque = true
        return renderer.uiImage
    }
}

#Preview {
    ShareCardView(holiday: Holiday.samples[0], year: 2027)
}
