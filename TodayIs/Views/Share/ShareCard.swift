//
//  ShareCard.swift
//  TodayIs
//

import ComposableArchitecture
import SwiftUI
import UniformTypeIdentifiers

enum ShareCardStyle: String, CaseIterable, Identifiable {
    case classic, poster, confetti, minimal
    case neon, postcard, comic, chalkboard

    var id: Self { self }
    var title: String { rawValue.capitalized }

    /// Part of Today Is Plus.
    var isPlus: Bool {
        switch self {
        case .classic, .poster, .confetti, .minimal: false
        case .neon, .postcard, .comic, .chalkboard: true
        }
    }

    /// Days of remembrance only get the calmer styles.
    static func available(for holiday: Holiday) -> [Self] {
        holiday.isSolemn == true ? allCases.filter { ![.confetti, .neon, .comic].contains($0) } : allCases
    }
}

extension SharedKey where Self == AppStorageKey<ShareCardStyle>.Default {
    /// The style used last time.
    static var shareCardStyle: Self { Self[.appStorage("shareCardStyle"), default: .classic] }
}

/// Renders the card only when someone picks where to share it.
struct ShareCard: Transferable {
    static let size = CGSize(width: 360, height: 450)

    let holiday: Holiday
    let date: Date
    var style = ShareCardStyle.classic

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
        let renderer = ImageRenderer(content: ShareCardView(card: self))
        renderer.scale = 3
        renderer.isOpaque = true
        return renderer.uiImage
    }

    var dateText: String { HolidayDetails.format(date, "MMMM d") }
}

/// The picture people send when they share a holiday.
struct ShareCardView: View {
    let card: ShareCard

    var body: some View {
        Group {
            switch card.style {
            case .classic: ClassicCard(card: card)
            case .poster: PosterCard(card: card)
            case .confetti: ConfettiCard(card: card)
            case .minimal: MinimalCard(card: card)
            case .neon: NeonCard(card: card)
            case .postcard: PostcardCard(card: card)
            case .comic: ComicCard(card: card)
            case .chalkboard: ChalkboardCard(card: card)
            }
        }
        .frame(width: ShareCard.size.width, height: ShareCard.size.height)
        .clipped()
        // The picture should look the same whatever the sender's settings are.
        .dynamicTypeSize(.large)
        .environment(\.colorScheme, .light)
    }
}

/// The card drawn at a smaller size, for previews.
struct ScaledCard: View {
    let card: ShareCard
    let width: CGFloat

    var body: some View {
        let scale = max(width, 1) / ShareCard.size.width
        ShareCardView(card: card)
            .scaleEffect(scale, anchor: .topLeading)
            .frame(width: ShareCard.size.width * scale, height: ShareCard.size.height * scale, alignment: .topLeading)
            // The poster's rays reach past its edges, and would take its neighbours' taps.
            .allowsHitTesting(false)
    }
}

private struct ClassicCard: View {
    let card: ShareCard

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(card.dateText)
                Spacer()
                Text("Today Is....")
            }
            .font(.system(size: 15, weight: .semibold))
            .opacity(0.85)

            Text(card.holiday.emoji)
                .font(.system(size: 120))
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            Text(card.holiday.name)
                .font(.system(size: 30, weight: .heavy, design: .rounded))
                .lineLimit(3)
                .minimumScaleFactor(0.6)
            Text(card.holiday.description)
                .font(.system(size: 17, weight: .medium))
                .lineLimit(4)
                .minimumScaleFactor(0.7)

            VStack(alignment: .leading, spacing: 3) {
                Text(card.holiday.celebrationTitle)
                    .font(.system(size: 13, weight: .bold))
                    .opacity(0.85)
                Text(card.holiday.celebration)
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
        .background(card.holiday.gradient)
    }
}

/// An old travel poster: sun rays, a thick frame and a big banner.
private struct PosterCard: View {
    let card: ShareCard

    private let cream = Color(red: 0.98, green: 0.94, blue: 0.84)
    private var ink: Color { Color(hue: card.holiday.hue, saturation: 0.75, brightness: 0.35) }

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                Rectangle().fill(cream)
                SunRays()
                    .fill(Color(hue: card.holiday.hue, saturation: 0.45, brightness: 0.9))
                Circle()
                    .fill(cream)
                    .frame(width: 180)
                Text(card.holiday.emoji)
                    .font(.system(size: 110))
            }
            .clipped()
            .overlay(alignment: .top) {
                Text(card.dateText.uppercased())
                    .font(.system(size: 14, weight: .heavy))
                    .tracking(3)
                    .foregroundStyle(cream)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(ink)
            }

            VStack(spacing: 8) {
                Text(card.holiday.name.uppercased())
                    .font(.system(size: 32, weight: .black).width(.condensed))
                    .lineLimit(3)
                    .minimumScaleFactor(0.6)
                Text(card.holiday.description)
                    .font(.system(size: 15, weight: .semibold))
                    .lineLimit(4)
                    .minimumScaleFactor(0.7)
                Text("TODAY IS....")
                    .font(.system(size: 11, weight: .heavy))
                    .tracking(3)
                    .opacity(0.8)
            }
            .multilineTextAlignment(.center)
            .foregroundStyle(cream)
            .padding(16)
            .frame(maxWidth: .infinity)
            .background(ink)
        }
        .border(ink, width: 6)
        .padding(12)
        .background(cream)
    }
}

private struct SunRays: Shape {
    func path(in rect: CGRect) -> Path {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let radius = hypot(rect.width, rect.height)
        let count = 16
        var path = Path()
        for ray in 0..<count {
            let start = Angle.degrees(Double(ray) / Double(count) * 360)
            path.move(to: center)
            path.addArc(
                center: center,
                radius: radius,
                startAngle: start,
                endAngle: start + .degrees(180 / Double(count)),
                clockwise: false
            )
            path.closeSubpath()
        }
        return path
    }
}

private struct ConfettiCard: View {
    let card: ShareCard

    var body: some View {
        VStack(spacing: 10) {
            Text(card.dateText)
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .background(accent, in: .capsule)

            Text(card.holiday.emoji)
                .font(.system(size: 130))
                .frame(maxHeight: .infinity)

            Text(card.holiday.name)
                .font(.system(size: 32, weight: .black, design: .rounded))
                .foregroundStyle(accent)
                .lineLimit(3)
                .minimumScaleFactor(0.6)
            Text(card.holiday.description)
                .font(.system(size: 17, weight: .semibold, design: .rounded))
                .lineLimit(4)
                .minimumScaleFactor(0.7)
            Text("Today Is....")
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .opacity(0.6)
                .padding(.top, 4)
        }
        .multilineTextAlignment(.center)
        .foregroundStyle(Color(white: 0.2))
        .padding(28)
        .frame(maxWidth: .infinity)
        .background { Confetti(seed: card.holiday.id) }
        .background(Color(hue: card.holiday.hue, saturation: 0.08, brightness: 1))
    }

    private var accent: Color { Color(hue: card.holiday.hue, saturation: 0.8, brightness: 0.55) }
}

/// Paper scraps that fall mostly around the edges, always in the same places for a holiday.
private struct Confetti: View {
    let seed: String

    var body: some View {
        Canvas { context, size in
            var state = seed.utf8.reduce(UInt64(5381)) { $0 &* 33 &+ UInt64($1) }
            func random() -> Double {
                state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
                return Double(state >> 33) / Double(UInt64(1) << 31)
            }
            let colors: [Color] = [.red, .orange, .yellow, .green, .blue, .purple, .pink]
            for index in 0..<110 {
                let x = random() * size.width
                let y = random() * size.height
                let angle = random() * 360
                let length = 7 + random() * 9
                // Keep the words readable.
                let isBehindText = y > size.height * 0.55 && x > 26 && x < size.width - 26
                guard !isBehindText else { continue }

                var piece = context
                piece.translateBy(x: x, y: y)
                piece.rotate(by: .degrees(angle))
                let rect = CGRect(x: -length / 2, y: -3, width: length, height: 6)
                let shape = index.isMultiple(of: 3)
                    ? Path(ellipseIn: CGRect(x: -4, y: -4, width: 8, height: 8))
                    : Path(roundedRect: rect, cornerRadius: 1.5)
                piece.fill(shape, with: .color(colors[index % colors.count].opacity(0.85)))
            }
        }
    }
}

private struct MinimalCard: View {
    let card: ShareCard

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(card.holiday.emoji)
                .font(.system(size: 60))
            Spacer(minLength: 0)
            Text(card.dateText)
                .font(.system(size: 15, design: .serif))
                .italic()
                .foregroundStyle(.secondary)
            Text(card.holiday.name)
                .font(.system(size: 36, weight: .medium, design: .serif))
                .lineLimit(4)
                .minimumScaleFactor(0.6)
            Rectangle()
                .fill(Color(hue: card.holiday.hue, saturation: 0.7, brightness: 0.6))
                .frame(width: 48, height: 3)
            Text(card.holiday.description)
                .font(.system(size: 17, design: .serif))
                .lineLimit(4)
                .minimumScaleFactor(0.7)
            Text("Today Is....")
                .font(.system(size: 12, design: .serif))
                .foregroundStyle(.secondary)
                .padding(.top, 10)
        }
        .foregroundStyle(Color(white: 0.1))
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(32)
        .background(Color(red: 0.99, green: 0.985, blue: 0.97))
    }
}

#Preview("Classic") { ShareCardView(card: ShareCard(holiday: Holiday.samples[0], date: .now)) }
#Preview("Poster") { ShareCardView(card: ShareCard(holiday: Holiday.samples[0], date: .now, style: .poster)) }
#Preview("Confetti") { ShareCardView(card: ShareCard(holiday: Holiday.samples[0], date: .now, style: .confetti)) }
#Preview("Minimal") { ShareCardView(card: ShareCard(holiday: Holiday.samples[0], date: .now, style: .minimal)) }
#Preview("Neon") { ShareCardView(card: ShareCard(holiday: Holiday.samples[0], date: .now, style: .neon)) }
#Preview("Postcard") { ShareCardView(card: ShareCard(holiday: Holiday.samples[0], date: .now, style: .postcard)) }
#Preview("Comic") { ShareCardView(card: ShareCard(holiday: Holiday.samples[0], date: .now, style: .comic)) }
#Preview("Chalkboard") { ShareCardView(card: ShareCard(holiday: Holiday.samples[0], date: .now, style: .chalkboard)) }
