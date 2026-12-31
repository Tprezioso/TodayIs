//
//  Holiday+Samples.swift
//  TodayIs
//

import Foundation

extension Holiday {
    public static let samples = [
        Holiday(
            id: "pizza-day",
            name: "National Pizza Day",
            emoji: "🍕",
            description: "A circle, cut into triangles, delivered in a square. Perfection.",
            celebration: "Order a topping you've never dared to try.",
            date: .fixed(month: 2, day: 9)
        ),
        Holiday(
            id: "toothache-day",
            name: "Toothache Day",
            emoji: "🦷",
            description: "A suspicious holiday to follow so much chocolate season.",
            celebration: "Floss like your dentist is watching.",
            date: .fixed(month: 2, day: 9)
        ),
    ]
}
