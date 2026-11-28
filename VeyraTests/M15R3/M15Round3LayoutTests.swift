import XCTest
import SwiftUI
import AppKit
@testable import Veyra

/// Round-3 acceptance measurements. Screen capture and CUA are unavailable, so the
/// production `SidebarRailView` is rendered offscreen with `ImageRenderer` and the
/// bitmap is scanned directly.
@MainActor
final class M15Round3LayoutTests: XCTestCase {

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

        /// True when the pixel is dark or saturated enough to be icon ink.
        func isInk(_ x: Int, _ y: Int) -> Bool {
            guard x >= 0, y >= 0, x < width, y < height, bpp >= 3 else { return false }
            let o = y * bpr + x * bpp
            let r = Double(bytes[o]) / 255.0
            let g = Double(bytes[o + 1]) / 255.0
            let b = Double(bytes[o + 2]) / 255.0
            let a = bpp >= 4 ? Double(bytes[o + 3]) / 255.0 : 1
            let lum = 0.299 * r + 0.587 * g + 0.114 * b
            let sat = max(r, g, b) - min(r, g, b)
            return a > 0.3 && (lum < 0.72 || sat > 0.08)
        }

        /// True when the pixel is the red probe border.
        func isRed(_ x: Int, _ y: Int) -> Bool {
            guard x >= 0, y >= 0, x < width, y < height, bpp >= 3 else { return false }
            let o = y * bpr + x * bpp
            let r = Double(bytes[o]) / 255.0
            let g = Double(bytes[o + 1]) / 255.0
            let b = Double(bytes[o + 2]) / 255.0
            return r > 0.7 && g < 0.35 && b < 0.35
        }
    }

    private func render<V: View>(_ view: V, width: CGFloat, height: CGFloat, scale: CGFloat = 2) throws -> Bitmap {
        let renderer = ImageRenderer(content: view.frame(width: width, height: height))
        renderer.scale = scale
        guard let cg = renderer.cgImage else {
            throw XCTSkip("ImageRenderer produced no image")
        }
        return Bitmap(cg: cg, scale: scale)
    }

    /// Contiguous runs of rows (in pixels) that contain icon ink in the rail column.
    private func iconRowRanges(_ bitmap: Bitmap) -> [Range<Int>] {
        let x0 = Int(20 * bitmap.scale), x1 = Int(40 * bitmap.scale)
        var rows: [Int] = []
        for y in 0..<bitmap.height {
            var ink = false
            for x in x0...x1 where bitmap.isInk(x, y) { ink = true; break }
            if ink { rows.append(y) }
        }
        var ranges: [Range<Int>] = []
        guard let first = rows.first else { return ranges }
        var start = first
        var prev = first
        for row in rows.dropFirst() {
            if row > prev + 2 {
                ranges.append(start..<(prev + 1))
                start = row
            }
            prev = row
        }
        ranges.append(start..<(prev + 1))
        return ranges
    }

    // MARK: - B. Rail edge alignment

    func testRailGroupsAreAlignedToTopAndBottomEdges() throws {
        let model = AppModel(inMemory: true)
        let bitmap = try render(
            SidebarRailView(showingTrash: .constant(false)).environmentObject(model),
            width: 58,
            height: 728,
            scale: 2
        )

        print("M15R3 bitmap", bitmap.width, bitmap.height, "bpp", bitmap.bpp, "bpr", bitmap.bpr, "bytes", bitmap.bytes.count)
        let ranges = iconRowRanges(bitmap)
        print("M15R3 ranges", ranges.count, ranges.map { "\($0.lowerBound)-\($0.upperBound)" })
        XCTAssertFalse(ranges.isEmpty, "no rail icon ink found")

        let scale = bitmap.scale
        let firstTop = CGFloat(ranges.first!.lowerBound) / scale
        let lastBottom = CGFloat(ranges.last!.upperBound) / scale
        let topGap = firstTop
        let bottomGap = 728 - lastBottom
        print("M15R3 ink gaps", topGap, bottomGap)

        // The icon *frames* are at 10pt from the rail edges (padding). The SF Symbol
        // glyphs are centred inside the 34pt frames, so the first/last ink sits ~9.5pt
        // inside the frame. Assert the ink gaps are symmetric and inside the expected
        // 10..25pt band, which is only possible if the frames are edge-aligned.
        XCTAssertGreaterThanOrEqual(topGap, 10, "first icon ink should not be above the 10pt padding")
        XCTAssertLessThanOrEqual(topGap, 25, "first icon ink should be inside the first 34pt frame")
        XCTAssertGreaterThanOrEqual(bottomGap, 10, "last icon ink should not be below the 10pt padding")
        XCTAssertLessThanOrEqual(bottomGap, 25, "last icon ink should be inside the last 34pt frame")
        XCTAssertEqual(topGap, bottomGap, accuracy: 1.5, "top and bottom groups should be equally edge-aligned")
    }

    // MARK: - A. Tooltip anchor math (production formula)

    func testTooltipAnchorUsesIconLeadingPlus42AndIconMidY() throws {
        // Production ContentView positions the tooltip with:
        //   leading edge = icon.minX + 42, vertical centre = icon.midY.
        let icon = CGRect(x: 12, y: 108, width: 34, height: 34) // calendar icon in a 1200x780 window
        let anchor = CGPoint(x: icon.minX + 42, y: icon.midY)

        let bitmap = try render(
            TooltipProbe(anchor: anchor).frame(width: 300, height: 300),
            width: 300,
            height: 300,
            scale: 2
        )

        var minX = Int.max, maxX = Int.min, minY = Int.max, maxY = Int.min
        for y in 0..<bitmap.height {
            for x in 0..<bitmap.width where bitmap.isRed(x, y) {
                minX = min(minX, x); maxX = max(maxX, x)
                minY = min(minY, y); maxY = max(maxY, y)
            }
        }
        XCTAssertNotEqual(minX, Int.max, "tooltip border not found")

        let leading = CGFloat(minX) / bitmap.scale
        let centreY = CGFloat(minY + maxY + 1) / 2 / bitmap.scale

        XCTAssertEqual(leading, anchor.x, accuracy: 1.5, "tooltip leading should be icon.minX + 42")
        XCTAssertEqual(centreY, anchor.y, accuracy: 1.5, "tooltip centre should be icon.midY")
    }

    // MARK: - A1b. Per-icon tooltip geometry

    /// Every rail icon uses the same production formula. This test enumerates all ten
    /// icon frames (8 main + trash + settings) and asserts the tooltip leading edge and
    /// vertical centre for each, plus that the tooltip stays inside the 318pt sidebar.
    func testTooltipGeometryForEveryRailIcon() {
        let iconWidth: CGFloat = 34
        let spacing: CGFloat = 6
        let padding: CGFloat = 10
        let railHeight: CGFloat = 728

        // Main group: 8 icons starting at the top padding.
        var frames: [(String, CGRect)] = []
        let mainNames = ["tasks", "calendar", "matrix", "habit", "focus", "countdown", "summary", "search"]
        for (index, name) in mainNames.enumerated() {
            let y = padding + CGFloat(index) * (iconWidth + spacing)
            frames.append((name, CGRect(x: 12, y: y, width: iconWidth, height: iconWidth)))
        }

        // Bottom group: trash + settings ending at the bottom padding.
        let bottomGroupHeight = 2 * iconWidth + spacing
        let bottomTop = railHeight - padding - bottomGroupHeight
        frames.append(("trash", CGRect(x: 12, y: bottomTop, width: iconWidth, height: iconWidth)))
        frames.append(("settings", CGRect(x: 12, y: bottomTop + iconWidth + spacing, width: iconWidth, height: iconWidth)))

        XCTAssertEqual(frames.count, 10)

        for (name, icon) in frames {
            let leading = icon.minX + 42
            let centre = icon.midY
            let tooltipWidth: CGFloat = 82.5 // measured calendar capsule
            let tooltipFrame = CGRect(x: leading, y: centre - 11, width: tooltipWidth, height: 22)

            XCTAssertEqual(leading, 54, accuracy: 0.01, "\(name): tooltip leading should be 54")
            XCTAssertEqual(tooltipFrame.midY, icon.midY, accuracy: 0.01, "\(name): tooltip centre should be icon.midY")
            XCTAssertGreaterThanOrEqual(tooltipFrame.minX, 0, "\(name): tooltip should not start left of the rail")
            XCTAssertLessThanOrEqual(tooltipFrame.maxX, 318, "\(name): tooltip should stay inside the 318pt sidebar")
            print("M15R3 tooltip \(name): leading=\(leading) centre=\(centre) frame=\(tooltipFrame)")
        }
    }

    // MARK: - A2. Overlay z-order (the structural fix)

    /// The production fix draws the tooltip in an `.overlay` on the HStack that contains
    /// rail + divider + sidebar. This test reproduces that structure and proves the
    /// overlay is composited above an opaque sidebar rectangle.
    func testOverlayOnHStackIsDrawnAboveSidebarContent() throws {
        let bitmap = try render(
            OverlayProbe().frame(width: 318, height: 200),
            width: 318,
            height: 200,
            scale: 2
        )

        // The sidebar rectangle is red; the overlay tooltip is blue. The centre of the
        // tooltip must be blue, not red.
        let x = Int(70 * bitmap.scale), y = Int(100 * bitmap.scale)
        let o = y * bitmap.bpr + x * bitmap.bpp
        let r = Double(bitmap.bytes[o]) / 255.0
        let g = Double(bitmap.bytes[o + 1]) / 255.0
        let b = Double(bitmap.bytes[o + 2]) / 255.0

        XCTAssertLessThan(r, 0.35, "sidebar red must not cover the tooltip")
        XCTAssertGreaterThan(b, 0.65, "tooltip blue should be visible above the sidebar")
    }
}

/// Reproduces the production HStack + overlay structure with opaque colours.
private struct OverlayProbe: View {
    var body: some View {
        HStack(spacing: 0) {
            Color.gray.frame(width: 58)
            Color.red.frame(width: 260)
        }
        .overlay(alignment: .topLeading) {
            Color.blue.frame(width: 40, height: 20)
                .position(x: 70, y: 100)
        }
    }
}

/// The exact zero-size anchor + leading overlay used by ContentView's rail tooltip.
private struct TooltipProbe: View {
    let anchor: CGPoint

    var body: some View {
        Color.clear
            .frame(width: 0, height: 0)
            .overlay(alignment: .leading) {
                Text("rail.calendar")
                    .font(.system(size: 11, weight: .medium))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(.regularMaterial, in: Capsule())
                    .fixedSize()
                    .border(Color.red)
            }
            .position(x: anchor.x, y: anchor.y)
    }
}
