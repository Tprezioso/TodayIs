//
//  PlusCards.swift
//  TodayIs
//

import SwiftUI

/// A glowing sign on a dark wall.
struct NeonCard: View {
    let card: ShareCard

    private var glow: Color { Color(hue: card.holiday.hue, saturation: 0.75, brightness: 1) }
    private var second: Color {
        Color(hue: (card.holiday.hue + 0.45).truncatingRemainder(dividingBy: 1), saturation: 0.6, brightness: 1)
    }

    var body: some View {
        VStack(spacing: 14) {
            Text(card.dateText.uppercased())
                .font(.system(size: 15, weight: .semibold, design: .rounded))
                .tracking(4)
                .foregroundStyle(second)
                .shadow(color: second, radius: 6)
            Text(card.holiday.emoji)
                .font(.system(size: 110))
                .shadow(color: glow.opacity(0.9), radius: 26)
                .frame(maxHeight: .infinity)
            Text(card.holiday.name)
                .font(.system(size: 34, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .shadow(color: glow, radius: 4)
                .shadow(color: glow, radius: 14)
                .lineLimit(3)
                .minimumScaleFactor(0.6)
            Text(card.holiday.description)
                .font(.system(size: 16, weight: .medium, design: .rounded))
                .foregroundStyle(.white.opacity(0.85))
                .lineLimit(4)
                .minimumScaleFactor(0.7)
            Text("Today Is....")
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .foregroundStyle(second)
        }
        .multilineTextAlignment(.center)
        .padding(34)
        .frame(maxWidth: .infinity)
        .overlay {
            RoundedRectangle(cornerRadius: 26)
                .strokeBorder(glow, lineWidth: 3)
                .shadow(color: glow, radius: 8)
                .padding(14)
        }
        .background(Color(hue: card.holiday.hue, saturation: 0.5, brightness: 0.1))
    }
}

/// The back of a postcard, with a stamp and a postmark.
struct PostcardCard: View {
    let card: ShareCard

    private var ink: Color { Color(hue: card.holiday.hue, saturation: 0.7, brightness: 0.4) }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Greetings from")
                        .font(.system(size: 22, design: .serif)).italic()
                    Text(card.dateText)
                        .font(.system(size: 28, weight: .bold, design: .serif))
                }
                Spacer()
                Text(card.holiday.emoji)
                    .font(.system(size: 54))
                    .frame(width: 88, height: 104)
                    .background(card.holiday.gradient)
                    .padding(6)
                    .background(.white)
                    .overlay { Rectangle().strokeBorder(ink.opacity(0.5), style: StrokeStyle(lineWidth: 2, dash: [4, 3])) }
                    .overlay(alignment: .bottomLeading) {
                        ZStack {
                            Circle().strokeBorder(lineWidth: 2)
                            Circle().strokeBorder(lineWidth: 1).padding(7)
                            Text("TODAY\nIS....").font(.system(size: 11, weight: .heavy)).multilineTextAlignment(.center)
                        }
                        .foregroundStyle(ink.opacity(0.75))
                        .frame(width: 66, height: 66)
                        .rotationEffect(.degrees(-14))
                        .offset(x: -40, y: 16)
                    }
            }
            Spacer(minLength: 0)
            Text(card.holiday.name)
                .font(.system(size: 32, weight: .bold, design: .serif))
                .lineLimit(3)
                .minimumScaleFactor(0.6)
            Text(card.holiday.description)
                .font(.system(size: 17, design: .serif)).italic()
                .lineLimit(4)
                .minimumScaleFactor(0.7)
            VStack(spacing: 16) {
                ForEach(0..<2, id: \.self) { _ in Rectangle().fill(ink.opacity(0.3)).frame(height: 1) }
            }
            .padding(.top, 8)
        }
        .foregroundStyle(ink)
        .padding(26)
        .background(Color(red: 0.98, green: 0.95, blue: 0.88))
        .padding(12)
        .background {
            // Airmail stripes around the edge.
            Canvas { context, size in
                context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.white))
                let colors: [Color] = [Color(red: 0.8, green: 0.2, blue: 0.2), .white, Color(red: 0.2, green: 0.35, blue: 0.65), .white]
                for index in 0..<60 {
                    let x = CGFloat(index) * 18 - size.height
                    var path = Path()
                    path.move(to: CGPoint(x: x, y: size.height))
                    path.addLine(to: CGPoint(x: x + 18, y: size.height))
                    path.addLine(to: CGPoint(x: x + 18 + size.height, y: 0))
                    path.addLine(to: CGPoint(x: x + size.height, y: 0))
                    path.closeSubpath()
                    context.fill(path, with: .color(colors[index % colors.count]))
                }
            }
        }
    }
}

/// A comic book panel with dots and a burst.
struct ComicCard: View {
    let card: ShareCard

    private var loud: Color { Color(hue: card.holiday.hue, saturation: 0.8, brightness: 0.95) }

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                loud
                Canvas { context, size in
                    for row in 0..<Int(size.height / 12) + 1 {
                        for column in 0..<Int(size.width / 12) + 1 {
                            let x = CGFloat(column) * 12 + (row.isMultiple(of: 2) ? 0 : 6)
                            let radius = 1 + 3.5 * CGFloat(row) * 12 / max(size.height, 1)
                            context.fill(
                                Path(ellipseIn: CGRect(x: x - radius, y: CGFloat(row) * 12 - radius, width: radius * 2, height: radius * 2)),
                                with: .color(.white.opacity(0.35))
                            )
                        }
                    }
                }
                Burst().fill(.yellow)
                    .overlay { Burst().stroke(.black, style: StrokeStyle(lineWidth: 5, lineJoin: .round)) }
                    .frame(width: 230, height: 210)
                Text(card.holiday.emoji).font(.system(size: 92))
            }
            .overlay(alignment: .topLeading) {
                Text(card.dateText.uppercased())
                    .font(.system(size: 15, weight: .black))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(.yellow)
                    .border(.black, width: 3)
                    .padding(10)
            }
            .clipped()
            .border(.black, width: 5)

            VStack(spacing: 8) {
                Text(card.holiday.name.uppercased())
                    .font(.system(size: 31, weight: .black).italic())
                    .lineLimit(3)
                    .minimumScaleFactor(0.55)
                Text(card.holiday.description)
                    .font(.system(size: 16, weight: .bold))
                    .lineLimit(4)
                    .minimumScaleFactor(0.7)
                Text("TODAY IS....")
                    .font(.system(size: 11, weight: .black))
                    .opacity(0.6)
            }
            .multilineTextAlignment(.center)
            .foregroundStyle(.black)
            .padding(14)
            .frame(maxWidth: .infinity)
        }
        .padding(12)
        .background(.white)
    }
}

private struct Burst: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let points = 28
        for index in 0..<points {
            let angle = Double(index) / Double(points) * 2 * .pi
            let reach = index.isMultiple(of: 2) ? 1 : 0.76
            let point = CGPoint(
                x: rect.midX + cos(angle) * rect.width / 2 * reach,
                y: rect.midY + sin(angle) * rect.height / 2 * reach
            )
            index == 0 ? path.move(to: point) : path.addLine(to: point)
        }
        path.closeSubpath()
        return path
    }
}

/// The sign outside a café.
struct ChalkboardCard: View {
    let card: ShareCard

    private let chalk = Color(red: 0.96, green: 0.95, blue: 0.9)
    private var tint: Color { Color(hue: card.holiday.hue, saturation: 0.35, brightness: 1) }

    var body: some View {
        VStack(spacing: 12) {
            Text("Today is")
                .font(.custom("Chalkduster", size: 20))
                .foregroundStyle(tint)
            Text(card.holiday.name)
                .font(.custom("Chalkduster", size: 32))
                .lineLimit(3)
                .minimumScaleFactor(0.5)
            HStack(spacing: 10) {
                line
                Text("★").foregroundStyle(tint)
                line
            }
            Text(card.holiday.emoji)
                .font(.system(size: 96))
                .frame(maxHeight: .infinity)
            Text(card.holiday.description)
                .font(.custom("Chalkduster", size: 16))
                .lineLimit(4)
                .minimumScaleFactor(0.6)
            Text(card.dateText)
                .font(.custom("Chalkduster", size: 15))
                .foregroundStyle(tint)
        }
        .multilineTextAlignment(.center)
        .foregroundStyle(chalk)
        .padding(26)
        .frame(maxWidth: .infinity)
        .background(Color(red: 0.15, green: 0.19, blue: 0.17))
        .padding(14)
        .background(Color(red: 0.55, green: 0.37, blue: 0.2))
    }

    private var line: some View { Rectangle().fill(chalk.opacity(0.6)).frame(height: 2) }
}
