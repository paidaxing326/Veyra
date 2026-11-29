import SwiftUI
import AppKit

// MARK: - Spacing

enum VeyraSpacing {
    static let xs: CGFloat = 4
    static let sm: CGFloat = 8
    static let md: CGFloat = 12
    static let lg: CGFloat = 16
    static let xl: CGFloat = 20
    static let xxl: CGFloat = 24
}

// MARK: - Radii

enum VeyraRadius {
    static let small: CGFloat = 8
    static let control: CGFloat = 10
    static let card: CGFloat = 16
    /// Settings grouping cards use the flatter 12pt radius (REQ-SET-001).
    static let settingsCard: CGFloat = 12
    static let large: CGFloat = 20
}

// MARK: - Theme

enum VeyraTheme {
    // Accent
    //
    // Computed so the six-colour accent preference takes effect everywhere the
    // design system is used (REQ-SET-002). The values are read from
    // `UserDefaults` on each access; views that need to redraw immediately when
    // the preference changes subscribe to the same key through `@AppStorage`.
    static var accent: Color { SettingsStore.accentPalette.color }
    static var accentStrong: Color { accent }
    static var accentSoft: Color { accent.opacity(0.12) }

    // Surfaces
    static let windowBackground = Color.veyraWindowBackground
    static let cardBackground = Color.veyraCardBackground
    static let separator = Color.primary.opacity(0.08)
    static let shadow = Color.black.opacity(0.06)
    static let sidebarSelection = Color.veyraSidebarSelection

    // Priority
    static let priorityHigh = Color.veyraPriorityHigh
    static let priorityMedium = Color.veyraPriorityMedium
    static let priorityLow = Color.veyraPriorityLow
    static let priorityNone = Color.secondary

    static let projectPalette: [String] = [
        "#5B5BD6", "#0A84FF", "#30B0C7", "#34C759",
        "#FF9F0A", "#FF375F", "#BF5AF2", "#FFB340"
    ]

    static let tagPalette: [Color] = [
        Color(hex: "#5B5BD6")!, Color(hex: "#0A84FF")!, Color(hex: "#30B0C7")!,
        Color(hex: "#34C759")!, Color(hex: "#FF9F0A")!, Color(hex: "#FF375F")!,
        Color(hex: "#BF5AF2")!, Color(hex: "#B08968")!
    ]

    static func priorityColor(_ priority: Int) -> Color {
        switch priority {
        case 3: priorityHigh
        case 2: priorityMedium
        case 1: priorityLow
        default: priorityNone
        }
    }

    static func priorityTitle(_ priority: Int) -> String {
        switch priority {
        case 3: String(localized: "priority.high")
        case 2: String(localized: "priority.medium")
        case 1: String(localized: "priority.low")
        default: String(localized: "priority.none")
        }
    }

    static func projectColor(_ hex: String) -> Color {
        Color(hex: hex) ?? accent
    }

    /// Deterministic (launch-stable) color for a tag name.
    static func tagColor(_ name: String) -> Color {
        let sum = name.lowercased().unicodeScalars.reduce(0) { $0 &+ Int($1.value) }
        return tagPalette[abs(sum) % tagPalette.count]
    }
}

// MARK: - Adaptive colors

private func adaptiveColor(light: NSColor, dark: NSColor) -> Color {
    Color(nsColor: NSColor(name: nil) { appearance in
        let match = appearance.bestMatch(from: [.aqua, .darkAqua]) ?? .aqua
        return match == .darkAqua ? dark : light
    })
}

private func srgb(_ red: CGFloat, _ green: CGFloat, _ blue: CGFloat) -> NSColor {
    NSColor(srgbRed: red, green: green, blue: blue, alpha: 1)
}

// MARK: - Type scale

/// All fixed-size text in the list, detail and calendar surfaces goes through
/// this helper so the Small / Standard / Large preference can rescale it.
enum VeyraFont {
    static func scaled(
        _ size: CGFloat,
        weight: Font.Weight = .regular,
        design: Font.Design = .default
    ) -> Font {
        .system(size: size * SettingsStore.fontScale, weight: weight, design: design)
    }
}

extension Color {
    /// Indigo `#5B5BD6`, brightened slightly in dark mode for contrast.
    static let veyraAccent = adaptiveColor(
        light: srgb(0.357, 0.357, 0.839),
        dark: srgb(0.545, 0.545, 0.980)
    )

    static let veyraAccentStrong = adaptiveColor(
        light: srgb(0.271, 0.271, 0.729),
        dark: srgb(0.647, 0.647, 1.000)
    )

    /// Soft lavender tint used for selection and secondary fills.
    static let veyraAccentSoft = adaptiveColor(
        light: srgb(0.925, 0.925, 0.996),
        dark: srgb(0.220, 0.220, 0.360)
    )

    static let veyraSidebarSelection = adaptiveColor(
        light: srgb(0.905, 0.905, 0.990),
        dark: srgb(0.240, 0.240, 0.390)
    )

    static let veyraCardBackground = adaptiveColor(
        light: srgb(1.000, 1.000, 1.000),
        dark: srgb(0.118, 0.118, 0.137)
    )

    static let veyraWindowBackground = adaptiveColor(
        light: srgb(0.965, 0.965, 0.980),
        dark: srgb(0.070, 0.070, 0.082)
    )

    static let veyraPriorityHigh = adaptiveColor(
        light: srgb(0.878, 0.263, 0.290),
        dark: srgb(1.000, 0.455, 0.467)
    )

    static let veyraPriorityMedium = adaptiveColor(
        light: srgb(0.780, 0.520, 0.020),
        dark: srgb(1.000, 0.722, 0.180)
    )

    static let veyraPriorityLow = adaptiveColor(
        light: srgb(0.145, 0.470, 0.780),
        dark: srgb(0.380, 0.720, 0.980)
    )

    /// Builds a light/dark adaptive colour from two hex values.
    static func veyraAdaptive(lightHex: String, darkHex: String) -> Color {
        adaptiveColor(
            light: NSColor(Color(hex: lightHex) ?? .accentColor),
            dark: NSColor(Color(hex: darkHex) ?? .accentColor)
        )
    }

    init?(hex: String) {
        var value = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if value.hasPrefix("#") { value.removeFirst() }
        guard value.count == 6, let rgb = UInt64(value, radix: 16) else { return nil }
        self.init(
            .sRGB,
            red: Double((rgb >> 16) & 0xFF) / 255,
            green: Double((rgb >> 8) & 0xFF) / 255,
            blue: Double(rgb & 0xFF) / 255,
            opacity: 1
        )
    }
}
