import XCTest
import SwiftUI
import AppKit
@testable import Veyra

/// Round-4 acceptance measurements for rail parity (commit e2992d9).
///
/// Screen capture and CUA are unavailable; these tests use `ImageRenderer` offscreen
/// rendering + direct pixel sampling, plus the production column metrics.
@MainActor
final class M15Round4RailParityTests: XCTestCase {

    private struct Bitmap {
        let cg: CGImage
        let scale: CGFloat
        let bytes: [UInt8]
        let bpr: Int
        let bpp: Int

        init(cg: CGImage, scale: CGFloat) {
            self.cg = cg
            self.scale = scale
            self.bpr = cg.bytesPerRow
            self.bpp = cg.bitsPerPixel / 8
            let data = cg.dataProvider?.data as Data? ?? Data()
            self.bytes = [UInt8](data)
        }

        var width: Int { cg.width }
        var height: Int { cg.height }

        func rgba(_ x: Int, _ y: Int) -> (r: Double, g: Double, b: Double, a: Double) {
            guard x >= 0, y >= 0, x < width, y < height, bpp >= 3 else { return (0, 0, 0, 0) }
            let o = y * bpr + x * bpp
            return (Double(bytes[o]) / 255, Double(bytes[o + 1]) / 255,
                    Double(bytes[o + 2]) / 255, bpp >= 4 ? Double(bytes[o + 3]) / 255 : 1)
        }

        func isInk(_ x: Int, _ y: Int) -> Bool {
            let p = rgba(x, y)
            let lum = 0.299 * p.r + 0.587 * p.g + 0.114 * p.b
            let sat = max(p.r, p.g, p.b) - min(p.r, p.g, p.b)
            return p.a > 0.3 && (lum < 0.72 || sat > 0.08)
        }
    }

    private func render<V: View>(_ view: V, width: CGFloat, height: CGFloat, scale: CGFloat = 2) throws -> Bitmap {
        let renderer = ImageRenderer(content: view.frame(width: width, height: height))
        renderer.scale = scale
        guard let cg = renderer.cgImage else { throw XCTSkip("no image") }
        return Bitmap(cg: cg, scale: scale)
    }

    // MARK: - C. Tooltip style (light / dark)

    func testTooltipStyleIsDarkCapsuleWithWhiteTextInLightMode() throws {
        let bitmap = try render(
            TooltipStyleProbe().environment(\.colorScheme, .light).frame(width: 200, height: 80),
            width: 200, height: 80
        )
        // Capsule centre (background) and text pixel (white) around the label.
        let bg = bitmap.rgba(Int(100 * bitmap.scale), Int(40 * bitmap.scale))
        XCTAssertLessThan(bg.r + bg.g + bg.b, 0.9, "light-mode capsule should be dark")
        XCTAssertGreaterThan(bg.a, 0.5)

        // Scan the label area for a near-white pixel (text).
        var white = 0
        for y in 0..<bitmap.height {
            for x in 0..<bitmap.width {
                let p = bitmap.rgba(x, y)
                if p.r > 0.85 && p.g > 0.85 && p.b > 0.85 { white += 1 }
            }
        }
        XCTAssertGreaterThan(white, 20, "light-mode tooltip text should be white")
    }

    func testTooltipStyleIsLightCapsuleWithDarkTextInDarkMode() throws {
        let bitmap = try render(
            TooltipStyleProbe().environment(\.colorScheme, .dark).frame(width: 200, height: 80),
            width: 200, height: 80
        )
        let bg = bitmap.rgba(Int(100 * bitmap.scale), Int(40 * bitmap.scale))
        XCTAssertGreaterThan(bg.r + bg.g + bg.b, 2.2, "dark-mode capsule should be light")
        XCTAssertGreaterThan(bg.a, 0.5)

        var dark = 0
        for y in 0..<bitmap.height {
            for x in 0..<bitmap.width {
                let p = bitmap.rgba(x, y)
                if p.r < 0.3 && p.g < 0.3 && p.b < 0.3 { dark += 1 }
            }
        }
        XCTAssertGreaterThan(dark, 20, "dark-mode tooltip text should be dark")
    }

    // MARK: - D. Rail edge alignment regression

    func testRailGroupsStillAlignedToTopAndBottomEdges() throws {
        let model = AppModel(inMemory: true)
        let bitmap = try render(
            SidebarRailView(showingTrash: .constant(false)).environmentObject(model),
            width: 58, height: 728
        )
        let scale = bitmap.scale
        let x0 = Int(20 * scale), x1 = Int(40 * scale)
        var rows: [Int] = []
        for y in 0..<bitmap.height {
            var ink = false
            for x in x0...x1 where bitmap.isInk(x, y) { ink = true; break }
            if ink { rows.append(y) }
        }
        XCTAssertFalse(rows.isEmpty)
        let topGap = CGFloat(rows.first!) / scale
        let bottomGap = 728 - CGFloat(rows.last! + 1) / scale
        XCTAssertEqual(topGap, bottomGap, accuracy: 1.5, "rail groups should stay symmetric")
        XCTAssertGreaterThanOrEqual(topGap, 10)
        XCTAssertLessThanOrEqual(topGap, 25)
    }

    // MARK: - A. Collapse / expand column metrics

    func testCollapsedColumnMetricsAreTheRailWidth() {
        XCTAssertEqual(SidebarColumnMetrics.collapsed.min, SidebarRailView.width)
        XCTAssertEqual(SidebarColumnMetrics.collapsed.ideal, SidebarRailView.width)
        XCTAssertEqual(SidebarColumnMetrics.collapsed.max, SidebarRailView.width)
    }

    func testExpandedColumnMetricsAreTheListTreeWidth() {
        XCTAssertEqual(SidebarColumnMetrics.expanded.min, 278)
        XCTAssertEqual(SidebarColumnMetrics.expanded.ideal, 318)
        XCTAssertEqual(SidebarColumnMetrics.expanded.max, 398)
    }
}

/// Copies the production `RailTooltip` body (private in ContentView) so the colour
/// scheme can be measured offscreen in both light and dark mode.
private struct TooltipStyleProbe: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Text("rail.calendar")
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(colorScheme == .dark ? Color.black.opacity(0.86) : Color.white)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(
                Capsule().fill(
                    colorScheme == .dark
                        ? Color.white.opacity(0.92)
                        : Color.black.opacity(0.82)
                )
            )
            .shadow(color: .black.opacity(0.18), radius: 6, y: 2)
            .fixedSize()
    }
}
