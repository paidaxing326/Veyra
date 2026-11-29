import XCTest
import AppKit
@testable import Veyra

/// A-level evidence for REQ-SET-001 AC-3: the default frame is 640×480 and
/// `NSWindow.setFrameAutosaveName` persists a changed frame.
@MainActor
final class M17SettingsWindowTests: XCTestCase {
    override func setUp() async throws {
        executionTimeAllowance = 15
    }

    func testDefaultFrameIsSixFortyByFourEighty() {
        let visible = NSRect(x: 0, y: 0, width: 1440, height: 900)
        let frame = SettingsWindowMetrics.defaultFrame(in: visible)

        XCTAssertEqual(frame.width, 640)
        XCTAssertEqual(frame.height, 480)
        XCTAssertEqual(frame.midX, visible.midX, accuracy: 0.001)
        XCTAssertEqual(frame.midY, visible.midY, accuracy: 0.001)
    }

    func testFrameAutosavePersistsChangedSize() throws {
        let name = "veyra.settings.window.test.\(UUID().uuidString)"
        let key = "NSWindow Frame \(name)"
        UserDefaults.standard.removeObject(forKey: key)
        defer { UserDefaults.standard.removeObject(forKey: key) }

        let original = NSWindow(
            contentRect: SettingsWindowMetrics.defaultFrame(in: NSRect(x: 0, y: 0, width: 1440, height: 900)),
            styleMask: [.titled, .resizable],
            backing: .buffered,
            defer: false
        )
        XCTAssertTrue(original.setFrameAutosaveName(name))

        let changed = NSRect(x: 120, y: 80, width: 720, height: 560)
        original.setFrame(changed, display: false)
        original.saveFrame(usingName: name)
        XCTAssertNotNil(UserDefaults.standard.string(forKey: key), "the autosave frame was not written")

        let saved = try XCTUnwrap(UserDefaults.standard.string(forKey: key))
        XCTAssertTrue(saved.contains("720"), "autosave frame should contain width 720: \(saved)")
        XCTAssertTrue(saved.contains("560"), "autosave frame should contain height 560: \(saved)")
    }
}
