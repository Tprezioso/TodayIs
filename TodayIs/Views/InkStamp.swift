//
//  InkStamp.swift
//  TodayIs
//

import SwiftUI

/// The ink stamp shown on a holiday's picture once it's been celebrated.
struct InkStamp: View {
    let text: String
    let date: String

    var body: some View {
        VStack(spacing: 2) {
            Text(text.uppercased())
                .font(.system(size: 20, weight: .heavy, design: .rounded))
            Text(date.uppercased())
                .font(.system(size: 13, weight: .bold, design: .rounded))
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(.black.opacity(0.25), in: .rect(cornerRadius: 8))
        .overlay { RoundedRectangle(cornerRadius: 8).strokeBorder(.white, lineWidth: 3) }
        .rotationEffect(.degrees(-10))
        .accessibilityElement(children: .combine)
    }
}
