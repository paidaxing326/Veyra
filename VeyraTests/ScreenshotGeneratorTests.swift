import XCTest
import SwiftUI
import AppKit
@testable import Veyra

/// Generates the README feature screenshots by hosting real views in an offscreen
/// window and caching the display (no Screen Recording permission required).
///
/// Opt-in only, so the normal suite stays fast:
///   VEYRA_SCREENSHOTS=1 xcodebuild ... -only-testing:VeyraTests/ScreenshotGeneratorTests test
@MainActor
final class ScreenshotGeneratorTests: XCTestCase {

    private var outDir: URL {
        URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("veyra-shots", isDirectory: true)
    }

    override func setUp() async throws {
        try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)
    }

    func testGenerateFeatureScreenshots() throws {
        guard ProcessInfo.processInfo.environment["VEYRA_SCREENSHOTS"] == "1" else {
            throw XCTSkip("set VEYRA_SCREENSHOTS=1 to generate README screenshots")
        }
        let model = Self.makeModel()

        // 1. Tasks: list + detail
        model.selection = .all
        try render(ContentView().environmentObject(model).modelContainer(model.container),
                   name: "01-tasks", size: NSSize(width: 1440, height: 900))

        // 1b. Matrix, full-bleed (audit MX-B1)
        model.selection = .matrix
        try render(ContentView().environmentObject(model).modelContainer(model.container),
                   name: "09-matrix-full", size: NSSize(width: 1440, height: 900))

        // 1b'. Matrix with the floating detail card open (SY-9)
        model.selectedTaskID = model.activeTasks.first?.id
        try render(ContentView().environmentObject(model).modelContainer(model.container),
                   name: "10-matrix-detail", size: NSSize(width: 1440, height: 900))
        model.selectedTaskID = nil

        // 1c. Board, full-bleed
        if let work = model.projects.first(where: { $0.name == "工作" }) {
            model.selection = .project(work.id)
        }
        model.selection = .all

        // 1d. Minimal library: one list, one task — the shape a brand-new user sees,
        // and the shape the "this is hard to use" report came from.
        let minimal = Self.makeMinimalModel()
        try render(ContentView().environmentObject(minimal).modelContainer(minimal.container),
                   name: "11-minimal-list", size: NSSize(width: 1200, height: 780))
        if let list = minimal.projects.first {
            minimal.selection = .project(list.id)
        }
        try render(ContentView().environmentObject(minimal).modelContainer(minimal.container),
                   name: "12-minimal-list-selected", size: NSSize(width: 1200, height: 780))

        // 1e. Minimal board: a list with no sections must be one column named after
        // the list, not "未分组".
        if let list = minimal.projects.first {
            try render(BoardView(projectID: list.id, listMode: .constant(.board)).environmentObject(minimal).modelContainer(minimal.container),
                       name: "13-minimal-board", size: NSSize(width: 1200, height: 780))
        }

        // 2. Calendar
        try render(CalendarView().environmentObject(model).modelContainer(model.container),
                   name: "02-calendar", size: NSSize(width: 1440, height: 900))

        // 3. Board
        if let project = model.projects.first(where: { $0.name == "工作" }) {
            try render(BoardView(projectID: project.id, listMode: .constant(.board)).environmentObject(model).modelContainer(model.container),
                       name: "03-board", size: NSSize(width: 1440, height: 900))
        }

        // 4. Matrix
        try render(MatrixView().environmentObject(model).modelContainer(model.container),
                   name: "04-matrix", size: NSSize(width: 1440, height: 900))

        // 5. Habits
        try render(HabitView().environmentObject(model).modelContainer(model.container),
                   name: "05-habits", size: NSSize(width: 1440, height: 900))

        // 6. Focus
        try render(FocusView().environmentObject(model).modelContainer(model.container),
                   name: "06-focus", size: NSSize(width: 1440, height: 900))

        // 7. Summary / weekly review
        try render(SummaryView().environmentObject(model).modelContainer(model.container),
                   name: "07-summary", size: NSSize(width: 1440, height: 900))

        // 8. Settings
        try render(SettingsView().environmentObject(model).modelContainer(model.container),
                   name: "08-settings", size: NSSize(width: 900, height: 700))

        print("SCREENSHOT_DIR=\(outDir.path)")
    }

    // MARK: - Helpers

    private func render<V: View>(_ view: V, name: String, size: NSSize) throws {
        let host = NSHostingView(rootView: view.frame(width: size.width, height: size.height))
        host.frame = NSRect(origin: .zero, size: size)
        let window = NSWindow(contentRect: host.frame, styleMask: [.titled], backing: .buffered, defer: false)
        window.contentView = host
        window.orderFrontRegardless()
        host.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.6))
        host.layoutSubtreeIfNeeded()

        // Cache the whole theme frame so the titlebar / toolbar backdrop is included.
        let target = window.contentView?.superview ?? host
        let rect = target.bounds
        guard let rep = target.bitmapImageRepForCachingDisplay(in: rect) else {
            XCTFail("no bitmap rep for \(name)"); return
        }
        target.cacheDisplay(in: rect, to: rep)
        guard let data = rep.representation(using: .png, properties: [:]) else {
            XCTFail("no png data for \(name)"); return
        }
        try data.write(to: outDir.appendingPathComponent("\(name).png"))
    }

    /// A brand-new library: one list, one task, nothing else.
    private static func makeMinimalModel() -> AppModel {
        let model = AppModel(inMemory: true)
        model.addProject(name: "1", colorHex: "#5B5BD6")
        let list = model.projects.first?.id
        model.addTask(title: "1", projectID: list)
        return model
    }

    private static func makeModel() -> AppModel {
        let model = AppModel(inMemory: true)

        model.addProject(name: "工作", colorHex: "#5E5CE6")
        model.addProject(name: "个人", colorHex: "#30D158")
        model.addProject(name: "Side Project", colorHex: "#FF9F0A")
        let work = model.projects.first { $0.name == "工作" }?.id
        let personal = model.projects.first { $0.name == "个人" }?.id
        let side = model.projects.first { $0.name == "Side Project" }?.id

        model.addTask(title: "准备季度汇报", notes: "整理 Q3 数据与图表，重点看留存与转化。", dueDate: .now, isAllDay: true, priority: 3, projectID: work)
        model.addTask(title: "Review PR #42", notes: "Check the recurrence engine changes and the new tests.", dueDate: .now.addingTimeInterval(3600), priority: 2, projectID: work)
        model.addTask(title: "写周报", notes: "本周完成：过滤器、日历拖拽、分组。", dueDate: .now.addingTimeInterval(7200), priority: 1, projectID: work)
        model.addTask(title: "买咖啡豆", dueDate: .now.addingTimeInterval(86400), priority: 0, projectID: personal)
        model.addTask(title: "预约牙医", notes: "周四下午", dueDate: .now.addingTimeInterval(172800), priority: 2, projectID: personal)
        model.addTask(title: "整理旧照片", priority: 0, projectID: personal)
        model.addTask(title: "读《设计中的设计》", notes: "第 3 章", priority: 1, projectID: personal)
        model.addTask(title: "Veyra 发布清单", notes: "签名、公证、README、用户指南。", priority: 3, projectID: side)
        model.addTask(title: "写发布说明", dueDate: .now.addingTimeInterval(259200), priority: 2, projectID: side)

        for task in model.tasks {
            if task.title.contains("PR") { model.toggleTag("urgent", on: task) }
            if task.title.contains("汇报") { model.toggleTag("work", on: task) }
            if task.title.contains("咖啡") { model.toggleTag("errand", on: task) }
        }

        // Give the 工作 list three board columns so the Kanban screenshot shows a board.
        if let work {
            let todo = model.addSection(name: "待办", to: work, kind: .kanbanColumn)
            let doing = model.addSection(name: "进行中", to: work, kind: .kanbanColumn)
            let done = model.addSection(name: "已完成", to: work, kind: .kanbanColumn)
            let workTasks = model.tasks.filter { $0.projectID == work }
            for (index, task) in workTasks.enumerated() {
                let target = index % 3 == 0 ? todo : (index % 3 == 1 ? doing : done)
                if let target { model.setSection(target.id, for: task) }
            }
            // One completed card per column so the `已完成 N` group renders.
            if let t = workTasks.first(where: { $0.title == "写周报" }) { model.toggleCompletion(t) }
        }

        model.moduleStore.addHabit(name: "晨间跑步", emoji: "🏃", frequency: .daily, targetCount: 1)
        model.moduleStore.addHabit(name: "阅读 30 分钟", emoji: "📚", frequency: .daily, targetCount: 1)

        model.selection = .all
        return model
    }
}
