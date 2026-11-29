import XCTest
@testable import Veyra

/// REQ-SET-002: the six accents must stay readable. Light variants carry white
/// labels (>= 4.5:1); dark variants sit on the dark window background.
final class M17SettingsAccentTests: XCTestCase {
    func testThereAreExactlySixAccents() {
        XCTAssertEqual(AccentPalette.allCases.count, 6)
        XCTAssertEqual(Set(AccentPalette.allCases.map(\.rawValue)).count, 6)
    }

    func testLightAccentsMeetContrastWithWhiteLabels() {
        for palette in AccentPalette.allCases {
            let ratio = contrastRatio(hex: palette.lightHex, against: "#FFFFFF")
            XCTAssertGreaterThanOrEqual(
                ratio, 4.5,
                "\(palette.rawValue) light accent is only \(ratio):1 against white"
            )
        }
    }

    func testDarkAccentsMeetContrastWithDarkBackground() {
        for palette in AccentPalette.allCases {
            let ratio = contrastRatio(hex: palette.darkHex, against: "#1E1E23")
            XCTAssertGreaterThanOrEqual(
                ratio, 4.5,
                "\(palette.rawValue) dark accent is only \(ratio):1 against the dark surface"
            )
        }
    }

    func testAccentSelectionChangesThemeAccent() {
        UserDefaults.standard.set("blue", forKey: SettingsKeys.accent)
        XCTAssertEqual(SettingsStore.accentPalette, .blue)
        UserDefaults.standard.set("pink", forKey: SettingsKeys.accent)
        XCTAssertEqual(SettingsStore.accentPalette, .pink)
        UserDefaults.standard.removeObject(forKey: SettingsKeys.accent)
    }

    // MARK: - WCAG math

    private func contrastRatio(hex: String, against other: String) -> Double {
        let l1 = relativeLuminance(hex: hex)
        let l2 = relativeLuminance(hex: other)
        return (max(l1, l2) + 0.05) / (min(l1, l2) + 0.05)
    }

    private func relativeLuminance(hex: String) -> Double {
        var value = hex.trimmingCharacters(in: .whitespaces)
        if value.hasPrefix("#") { value.removeFirst() }
        guard value.count == 6, let rgb = UInt64(value, radix: 16) else { return 0 }
        let channels = [
            Double((rgb >> 16) & 0xFF) / 255,
            Double((rgb >> 8) & 0xFF) / 255,
            Double(rgb & 0xFF) / 255
        ]
        let linear = channels.map { channel in
            channel <= 0.03928 ? channel / 12.92 : pow((channel + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear[0] + 0.7152 * linear[1] + 0.0722 * linear[2]
    }
}
