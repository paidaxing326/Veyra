import XCTest
import Carbon.HIToolbox
@testable import Veyra

/// REQ-UX-001 AC-2: Carbon registration, settings overrides, failure handling and
/// sleep/wake cleanup. The fake registrar keeps the system hotkey table untouched.
@MainActor
final class M16ShellGlobalHotkeyTests: XCTestCase {
    private final class FakeHotkeyRegistrar: HotkeyRegistering {
        var installed = false
        var handler: (@MainActor (UInt32) -> Void)?
        var records: [(keyCode: UInt32, modifiers: UInt32, id: UInt32)] = []
        var registered: [UInt32: (keyCode: UInt32, modifiers: UInt32)] = [:]
        var unregistered: [UInt32] = []
        var failingIDs: Set<UInt32> = []
        var failingAttempts: [UInt32: Int] = [:]
        var installResult = true

        var registeredIDs: [UInt32] { Array(registered.keys) }

        func install(handler: @escaping @MainActor (UInt32) -> Void) -> Bool {
            self.handler = handler
            installed = true
            return installResult
        }

        func register(keyCode: UInt32, modifiers: UInt32, id: UInt32) -> Bool {
            records.append((keyCode, modifiers, id))
            if let remaining = failingAttempts[id], remaining > 0 {
                failingAttempts[id] = remaining - 1
                return false
            }
            guard !failingIDs.contains(id) else { return false }
            registered[id] = (keyCode, modifiers)
            return true
        }

        func unregister(id: UInt32) {
            registered[id] = nil
            unregistered.append(id)
        }

        func unregisterAll() {
            for id in Array(registered.keys) {
                unregister(id: id)
            }
        }

        func uninstall() {
            unregisterAll()
            handler = nil
            installed = false
        }
    }

    private var registrar: FakeHotkeyRegistrar!
    private var service: GlobalHotkeyService!

    override func setUp() async throws {
        ShortcutStore.resetAll()
        registrar = FakeHotkeyRegistrar()
        service = GlobalHotkeyService(registrar: registrar)
    }

    override func tearDown() async throws {
        service?.stop()
        ShortcutStore.resetAll()
    }

    // MARK: - Key mapping

    func testKeyCodeMapping() {
        XCTAssertEqual(CarbonKeyCode.code(for: "n"), UInt32(kVK_ANSI_N))
        XCTAssertEqual(CarbonKeyCode.code(for: "v"), UInt32(kVK_ANSI_V))
        XCTAssertEqual(CarbonKeyCode.code(for: "space"), UInt32(kVK_Space))
        XCTAssertEqual(CarbonKeyCode.code(for: "return"), UInt32(kVK_Return))
        XCTAssertEqual(CarbonKeyCode.code(for: "leftArrow"), UInt32(kVK_LeftArrow))
        XCTAssertEqual(CarbonKeyCode.code(for: "f5"), UInt32(kVK_F5))
        XCTAssertNil(CarbonKeyCode.code(for: "not-a-key"))
    }

    func testModifierMask() {
        XCTAssertEqual(
            CarbonKeyCode.modifierMask(for: ["cmd", "shift"]),
            UInt32(cmdKey | shiftKey)
        )
        XCTAssertEqual(
            CarbonKeyCode.modifierMask(for: ["opt", "cmd"]),
            UInt32(optionKey | cmdKey)
        )
        XCTAssertEqual(
            CarbonKeyCode.modifierMask(for: ["ctrl"]),
            UInt32(controlKey)
        )
        XCTAssertEqual(CarbonKeyCode.modifierMask(for: []), 0)
    }

    // MARK: - Registration

    func testStartRegistersCatalogDefaults() {
        service.start()

        XCTAssertTrue(registrar.installed)
        XCTAssertEqual(registrar.registered[1]?.keyCode, UInt32(kVK_ANSI_N))
        XCTAssertEqual(registrar.registered[1]?.modifiers, UInt32(cmdKey | shiftKey))
        XCTAssertEqual(registrar.registered[2]?.keyCode, UInt32(kVK_ANSI_V))
        XCTAssertEqual(registrar.registered[2]?.modifiers, UInt32(optionKey | cmdKey))
        XCTAssertTrue(service.isRunning)
    }

    func testRefreshPicksUpSettingsOverride() throws {
        let entry = try XCTUnwrap(ShortcutCatalog.entryByID["global.quickAdd"])
        service.start()

        ShortcutStore.set(ShortcutCombo(storage: "cmd+shift+9"), for: entry)
        service.refresh()

        XCTAssertEqual(registrar.registered[1]?.keyCode, UInt32(kVK_ANSI_9))
        XCTAssertEqual(registrar.registered[1]?.modifiers, UInt32(cmdKey | shiftKey))
    }

    func testRefreshPicksUpToggleMainWindowOverride() throws {
        let entry = try XCTUnwrap(ShortcutCatalog.entryByID["global.toggleMainWindow"])
        service.start()

        ShortcutStore.set(ShortcutCombo(storage: "ctrl+alt+t"), for: entry)
        service.refresh()

        XCTAssertEqual(registrar.registered[2]?.keyCode, UInt32(kVK_ANSI_T))
        XCTAssertEqual(registrar.registered[2]?.modifiers, UInt32(controlKey | optionKey))
    }

    // MARK: - Failure

    func testRegistrationFailureIsReportedAndDoesNotCrash() {
        registrar.failingIDs = [GlobalHotkeyAction.quickAdd.hotKeyID]
        service.start()

        XCTAssertEqual(service.lastFailure?.action, .quickAdd)
        XCTAssertEqual(service.lastFailure?.reason, .registrationFailed)
        XCTAssertEqual(service.lastFailure?.combo.storageString, "cmd+shift+n")
        XCTAssertNotNil(registrar.registered[GlobalHotkeyAction.toggleMainWindow.hotKeyID])
    }

    func testInvalidKeyIsReportedWithoutRegistering() throws {
        let entry = try XCTUnwrap(ShortcutCatalog.entryByID["global.toggleMainWindow"])
        ShortcutStore.set(ShortcutCombo(key: "not-a-key", modifiers: ["cmd"]), for: entry)
        service.refresh()

        XCTAssertEqual(service.lastFailure?.action, .toggleMainWindow)
        XCTAssertEqual(service.lastFailure?.reason, .invalidKey)
        XCTAssertNil(registrar.registered[GlobalHotkeyAction.toggleMainWindow.hotKeyID])
    }

    func testFailureMessageMentionsTheCombination() {
        registrar.failingIDs = [GlobalHotkeyAction.quickAdd.hotKeyID]
        service.start()

        let message = service.lastFailure?.message ?? ""
        XCTAssertTrue(message.contains("⌘⇧N"), "message should mention the combination: \(message)")
    }

    // MARK: - Lifecycle

    func testStopUnregistersEverything() {
        service.start()
        XCTAssertEqual(registrar.registered.count, 2)

        service.stop()

        XCTAssertTrue(registrar.registered.isEmpty)
        XCTAssertFalse(service.isRunning)
        XCTAssertEqual(registrar.unregistered.count, 2)
    }

    func testSuspendUnregistersAndResumeRestores() {
        service.start()
        XCTAssertEqual(registrar.registered.count, 2)

        service.suspend()
        XCTAssertTrue(registrar.registered.isEmpty)

        service.resume()
        XCTAssertEqual(registrar.registered.count, 2)
    }

    func testFailedOverrideRollsBackToPreviousCombination() throws {
        service.start()
        let entry = try XCTUnwrap(ShortcutCatalog.entryByID["global.quickAdd"])

        // The new combination fails once; the rollback re-registers the old one.
        registrar.failingAttempts[GlobalHotkeyAction.quickAdd.hotKeyID] = 1
        ShortcutStore.set(ShortcutCombo(storage: "cmd+shift+9"), for: entry)
        service.refresh()

        XCTAssertEqual(service.lastFailure?.action, .quickAdd)
        XCTAssertEqual(service.lastFailure?.combo.storageString, "cmd+shift+9")
        XCTAssertEqual(
            registrar.registered[GlobalHotkeyAction.quickAdd.hotKeyID]?.keyCode,
            UInt32(kVK_ANSI_N),
            "the previous working combination must be restored"
        )
    }

    func testInstallFailureIsReportedWithoutCrashing() {
        registrar.installResult = false
        service.start()

        XCTAssertEqual(service.lastFailure?.reason, .registrationFailed)
        XCTAssertTrue(service.isRunning)
    }

    func testStartIsIdempotent() {
        service.start()
        service.start()

        XCTAssertEqual(registrar.records.count, 2, "each action should register exactly once")
        XCTAssertEqual(registrar.registered.count, 2)
    }

    // MARK: - Dispatch

    func testInstalledHandlerDispatchesActions() {
        var quickAddCount = 0
        var toggleCount = 0
        service.onQuickAdd = { quickAddCount += 1 }
        service.onToggleMainWindow = { toggleCount += 1 }
        service.start()

        registrar.handler?(GlobalHotkeyAction.quickAdd.hotKeyID)
        registrar.handler?(GlobalHotkeyAction.toggleMainWindow.hotKeyID)
        registrar.handler?(99)

        XCTAssertEqual(quickAddCount, 1)
        XCTAssertEqual(toggleCount, 1)
    }

    func testClearFailureRemovesTheBannerState() {
        registrar.failingIDs = [GlobalHotkeyAction.quickAdd.hotKeyID]
        service.start()
        XCTAssertNotNil(service.lastFailure)

        service.clearFailure()
        XCTAssertNil(service.lastFailure)
    }
}
