//
//  IconNames.swift
//  TodayIs
//
//  Created by Thomas Prezioso Jr on 6/3/21.
//

import UIKit

/// The app icons people can pick from. Each raw value is an icon set in the asset catalog, and
/// is also listed in the "Alternate App Icon Sets" build setting.
enum AppIconChoice: String, CaseIterable, Identifiable {
    case red = "AppIcon"
    case blue = "Blue"
    case green = "Green"
    case pink = "Pink"
    case party = "Party"
    case rainbow = "Rainbow"
    case donut = "Donut"
    case pizza = "Pizza"
    case cat = "Cat"
    case pumpkin = "Pumpkin"
    case snowman = "Snowman"
    case neon = "Neon"
    case classic = "Classic"

    var id: Self { self }

    var name: String { self == .red ? "Red" : rawValue }

    /// Icon sets can't be shown in the app, so each has a small copy.
    var previewName: String { "\(rawValue)Preview" }

    /// The system uses `nil` for the main icon.
    var alternateName: String? { self == .red ? nil : rawValue }

    @MainActor static var current: Self {
        UIApplication.shared.alternateIconName.flatMap(Self.init) ?? .red
    }
}
