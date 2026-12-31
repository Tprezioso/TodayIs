//
//  Holiday+Style.swift
//  TodayIs
//

import SwiftUI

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
