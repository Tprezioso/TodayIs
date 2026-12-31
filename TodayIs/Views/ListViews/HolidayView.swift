//
//  HolidayView.swift
//  TodayIs
//
//  Created by Thomas Prezioso Jr on 10/23/23.
//

import SwiftUI

public struct HolidayView: View {
    /// One column on iPhone, two or more on iPad.
    static let columns = [GridItem(.adaptive(minimum: 340), spacing: 20)]

    public init(holiday: Holiday) {
        self.holiday = holiday
    }
    public var holiday: Holiday

    public var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(holiday.emoji)
                .font(.system(size: 56))
                .accessibilityHidden(true)
            Spacer(minLength: 0)
            Text(holiday.name)
                .font(.title2)
                .bold()
            Text(holiday.description)
                .font(.subheadline)
                .bold()
        }
        .multilineTextAlignment(.leading)
        .foregroundStyle(.white)
        .padding()
        .frame(maxWidth: .infinity, minHeight: 200, alignment: .leading)
        .background(holiday.gradient, in: .rect(cornerRadius: 10))
    }
}

/// A large emoji on the holiday's colour, used in place of a photo.
struct HolidayArtwork: View {
    let holiday: Holiday

    var body: some View {
        RoundedRectangle(cornerRadius: 10)
            .fill(holiday.gradient)
            .overlay {
                Text(holiday.emoji).font(.system(size: 110))
            }
            .accessibilityHidden(true)
    }
}

extension Holiday {
    /// A colour derived from the id, so a holiday always looks the same.
    var hue: Double {
        Double(id.unicodeScalars.reduce(0) { ($0 * 31 + Int($1.value)) % 360 }) / 360
    }

    var gradient: LinearGradient {
        LinearGradient(
            colors: [
                Color(hue: hue, saturation: 0.65, brightness: 0.6),
                Color(hue: hue, saturation: 0.8, brightness: 0.4),
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

#Preview {
    HolidayView(holiday: Holiday.samples[0])
}
