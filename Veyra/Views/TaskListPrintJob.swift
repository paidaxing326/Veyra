import SwiftUI
import AppKit

// MARK: - Mode

/// IMP-06: the two things a printed list can contain.
enum TaskListPrintMode: String, CaseIterable, Identifiable {
    /// One line per task: the title (and its completion mark), nothing else.
    case titlesOnly
    /// Title plus due date, priority, tags, notes and subtasks.
    case titlesAndContent

    var id: String { rawValue }

    var localizedTitle: String {
        switch self {
        case .titlesOnly:
            VeyraL10n.text("print.list.mode.titlesOnly", en: "Titles Only", zh: "仅标题")
        case .titlesAndContent:
            VeyraL10n.text("print.list.mode.titlesAndContent", en: "Titles & Content", zh: "标题和内容")
        }
    }
}

// MARK: - Job

/// IMP-05: a printable snapshot of the task list the user is looking at.
///
/// The job is pure data plus an attributed string, so its content and pagination can be
/// asserted without opening a print panel. Drawing is a separate `NSView`.
struct TaskListPrintJob {
    /// Running header height and footer height, in points.
    static let headerHeight: CGFloat = 24
    static let footerHeight: CGFloat = 24

    /// Localised document title ("Task List" / "任务列表").
    let documentTitle: String
    /// The list the tasks were taken from, printed in the running header.
    let listName: String
    /// "12 tasks · Nov 29, 2026".
    let subtitle: String
    let tasks: [TaskItem]
    let mode: TaskListPrintMode
    let checklistByTask: [UUID: [ChecklistItem]]
    let date: Date

    // MARK: Content

    /// The printable body. The header and footer are drawn by `TaskListPrintView`, so
    /// this string only contains the document title and the tasks.
    func bodyText() -> NSAttributedString {
        let result = NSMutableAttributedString()

        append(documentTitle, to: result, font: .systemFont(ofSize: 21, weight: .semibold), spacing: 3)
        append(subtitle, to: result, font: .systemFont(ofSize: 10), color: NSColor.gray, spacing: 16)

        if tasks.isEmpty {
            append(
                VeyraL10n.text("print.list.empty", en: "No tasks to print.", zh: "没有可打印的任务。"),
                to: result,
                font: .systemFont(ofSize: 11),
                color: NSColor.gray,
                spacing: 0
            )
            return result
        }

        for (index, task) in tasks.enumerated() {
            appendTask(task, to: result)
            if index < tasks.count - 1 {
                append("\n", to: result, font: .systemFont(ofSize: 6), spacing: 0)
            }
        }

        // A trailing blank line would be laid out as its own (empty) line fragment, so a
        // document that exactly fills its last page could spill into an empty page.
        while result.length > 0, result.string.hasSuffix("\n") {
            result.replaceCharacters(
                in: NSRange(location: result.length - 1, length: 1),
                with: ""
            )
        }

        return result
    }

    private func appendTask(_ task: TaskItem, to result: NSMutableAttributedString) {
        let title = task.title.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolved = title.isEmpty
            ? VeyraL10n.text("detail.untitled", en: "Untitled Task", zh: "未命名任务")
            : title
        let mark = task.isCompleted ? "☑" : "☐"
        let color: NSColor = task.isCompleted ? .gray : .black

        append(
            "\(mark)  \(resolved)",
            to: result,
            font: .systemFont(ofSize: 12, weight: .semibold),
            color: color,
            spacing: 2
        )

        guard mode == .titlesAndContent else { return }

        let meta = metaLine(for: task)
        if !meta.isEmpty {
            append(
                "      \(meta)",
                to: result,
                font: .systemFont(ofSize: 9.5),
                color: NSColor.gray,
                spacing: 4
            )
        }

        let notes = task.notes.trimmingCharacters(in: .whitespacesAndNewlines)
        if !notes.isEmpty {
            append(
                "      \(notes.replacingOccurrences(of: "\n", with: "\n      "))",
                to: result,
                font: .systemFont(ofSize: 10.5),
                color: .black,
                spacing: 6
            )
        }

        let items = (checklistByTask[task.id] ?? []).sorted { $0.sortOrder < $1.sortOrder }
        for item in items {
            let itemMark = item.isCompleted ? "☑" : "☐"
            append(
                "      \(itemMark)  \(item.title)",
                to: result,
                font: .systemFont(ofSize: 10.5),
                color: item.isCompleted ? .gray : .black,
                spacing: 1
            )
        }

        if !meta.isEmpty || !notes.isEmpty || !items.isEmpty {
            append("\n", to: result, font: .systemFont(ofSize: 4), spacing: 0)
        }
    }

    /// `"Due Nov 29, 2026 · High · #work"` — the same rows the text export writes.
    ///
    /// `TaskTextExporter.metadata` is `private` to the M1.6-C file, so the rows are
    /// rebuilt here rather than widening that API for one caller.
    private func metaLine(for task: TaskItem) -> String {
        var rows: [String] = []

        if let due = task.dueDate {
            let text = task.isAllDay
                ? due.formatted(date: .abbreviated, time: .omitted)
                : due.formatted(date: .abbreviated, time: .shortened)
            rows.append(
                "\(VeyraL10n.text("export.due", en: "Due", zh: "截止")) \(text)"
            )
        }

        if !task.tags.isEmpty {
            rows.append(
                "\(VeyraL10n.text("export.tags", en: "Tags", zh: "标签")) \(task.tags.map { "#\($0)" }.joined(separator: " "))"
            )
        }

        // "Priority: None" is noise on paper — only tasks that actually have one print it.
        if task.priority > 0 {
            rows.append(
                "\(VeyraL10n.text("export.priority", en: "Priority", zh: "优先级")) \(VeyraTheme.priorityTitle(task.priority))"
            )
        }

        return rows.joined(separator: "   ·   ")
    }

    private func append(
        _ text: String,
        to result: NSMutableAttributedString,
        font: NSFont,
        // Fixed colours on purpose: `labelColor` resolves to white in dark mode, and a
        // printed page is always white.
        color: NSColor = .black,
        spacing: CGFloat
    ) {
        let paragraph = NSMutableParagraphStyle()
        paragraph.paragraphSpacing = spacing
        result.append(NSAttributedString(
            string: text + "\n",
            attributes: [
                .font: font,
                .foregroundColor: color,
                .paragraphStyle: paragraph
            ]
        ))
    }

    // MARK: Pagination

    /// The body split into page-sized character ranges.
    ///
    /// The header and the footer are outside the flow, so TextKit is given the height
    /// that is actually left for text — otherwise page 2 would start under the footer.
    @MainActor
    func pages(pageWidth: CGFloat, pageHeight: CGFloat) -> [TaskPrintPage] {
        TaskPrintPaginator.pages(
            for: bodyText(),
            pageWidth: max(1, pageWidth),
            pageHeight: max(1, pageHeight - Self.headerHeight - Self.footerHeight)
        )
    }

    @MainActor
    func pageCount(pageWidth: CGFloat, pageHeight: CGFloat) -> Int {
        pages(pageWidth: pageWidth, pageHeight: pageHeight).count
    }

    /// `"Page 1 of 3"` / `"第 1 页 / 共 3 页"`.
    static func pageNumberText(page: Int, total: Int) -> String {
        String(
            format: VeyraL10n.text(
                "print.list.page.format",
                en: "Page %d of %d",
                zh: "第 %d 页 / 共 %d 页"
            ),
            page,
            total
        )
    }
}

// MARK: - Factory

extension TaskListPrintJob {
    /// Snapshots what the user currently sees: the selected list / saved filter /
    /// search, honouring "Show Completed". Completed tasks are included exactly when
    /// the list shows them, which is what `filteredTasks` already encodes.
    @MainActor
    static func make(from model: AppModel, mode: TaskListPrintMode) -> TaskListPrintJob? {
        let visible = visibleTasks(in: model)
        guard !visible.isEmpty else { return nil }

        var checklist: [UUID: [ChecklistItem]] = [:]
        for item in model.checklistItems {
            checklist[item.taskID, default: []].append(item)
        }

        let listName = listName(in: model)
        return TaskListPrintJob(
            documentTitle: VeyraL10n.text("print.list.title", en: "Task List", zh: "任务列表"),
            listName: listName,
            subtitle: subtitle(count: visible.count, date: .now),
            tasks: visible,
            mode: mode,
            checklistByTask: checklist,
            date: .now
        )
    }

    /// Exactly the rows `TaskListView` draws: the Completed archive also hides
    /// "Won't Do" rows, and the printout must not disagree with the screen.
    @MainActor
    static func visibleTasks(in model: AppModel) -> [TaskItem] {
        if model.currentFilter == .completed {
            return model.filteredTasks.filter { $0.status != .wontDo }
        }
        return model.filteredTasks
    }

    /// Mirrors `TaskListView.listTitle`, which is `private` to that file.
    @MainActor
    static func listName(in model: AppModel) -> String {
        if case .savedFilter(let id) = model.currentFilter,
           let filter = model.filters.first(where: { $0.id == id }) {
            return filter.name
        }

        switch model.currentFilter {
        case .project(let id):
            return model.projects.first(where: { $0.id == id })?.name
                ?? String(localized: "sidebar.projects")
        case .tag(let name):
            return "#\(name)"
        default:
            return model.currentFilter.localizedTitle
        }
    }

    static func subtitle(count: Int, date: Date) -> String {
        let countText = String(
            format: VeyraL10n.text(
                "print.list.count.format",
                en: "%d tasks",
                zh: "%d 个任务"
            ),
            count
        )
        let dateText = date.formatted(date: .abbreviated, time: .omitted)
        return "\(countText)   ·   \(dateText)"
    }
}

// MARK: - Print view

/// Draws one printed page: running header, the page's slice of the body, page number.
///
/// `knowsPageRange` reports the paginator's count and `rectForPage` always returns the
/// same page-sized rect, so AppKit asks for exactly one draw per page instead of
/// slicing the view itself.
private final class TaskListPrintView: NSView {
    private let job: TaskListPrintJob
    private let body: NSAttributedString
    private let pages: [TaskPrintPage]
    private let pageSize: NSSize

    override var isFlipped: Bool { true }
    override var isOpaque: Bool { true }

    init(job: TaskListPrintJob, pages: [TaskPrintPage], pageSize: NSSize) {
        self.job = job
        self.body = job.bodyText()
        self.pages = pages
        self.pageSize = pageSize
        super.init(frame: NSRect(origin: .zero, size: pageSize))
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    private var contentRect: NSRect {
        NSRect(
            x: 0,
            y: TaskListPrintJob.headerHeight,
            width: pageSize.width,
            height: pageSize.height - TaskListPrintJob.headerHeight - TaskListPrintJob.footerHeight
        )
    }

    override func knowsPageRange(_ range: NSRangePointer) -> Bool {
        range.pointee = NSRange(location: 1, length: max(1, pages.count))
        return true
    }

    override func rectForPage(_ page: Int) -> NSRect {
        NSRect(origin: .zero, size: pageSize)
    }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.white.setFill()
        NSRect(origin: .zero, size: pageSize).fill()

        let page = NSPrintOperation.current?.currentPage ?? 1

        drawHeader()
        drawFooter(page: page)

        guard pages.indices.contains(page - 1) else { return }
        let range = pages[page - 1].characterRange
        guard range.length > 0 else { return }

        body.attributedSubstring(from: range).draw(
            with: contentRect,
            options: [.usesLineFragmentOrigin, .usesFontLeading]
        )
    }

    private func drawHeader() {
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 9, weight: .medium),
            .foregroundColor: NSColor.gray
        ]
        job.listName.draw(at: NSPoint(x: 0, y: 7), withAttributes: attributes)

        let brand = "Veyra" as NSString
        let brandSize = brand.size(withAttributes: attributes)
        brand.draw(
            at: NSPoint(x: pageSize.width - brandSize.width, y: 7),
            withAttributes: attributes
        )

        NSColor(white: 0.82, alpha: 1).setStroke()
        let rule = NSBezierPath()
        rule.lineWidth = 0.5
        rule.move(to: NSPoint(x: 0, y: TaskListPrintJob.headerHeight - 6))
        rule.line(to: NSPoint(x: pageSize.width, y: TaskListPrintJob.headerHeight - 6))
        rule.stroke()
    }

    private func drawFooter(page: Int) {
        let text = TaskListPrintJob.pageNumberText(page: page, total: pages.count) as NSString
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 9),
            .foregroundColor: NSColor.gray
        ]
        let size = text.size(withAttributes: attributes)
        text.draw(
            at: NSPoint(x: (pageSize.width - size.width) / 2, y: pageSize.height - 16),
            withAttributes: attributes
        )
    }
}

// MARK: - Runner

@MainActor
enum TaskListPrintRunner {
    /// IMP-05: opens the system print panel for `job`.
    static func print(_ job: TaskListPrintJob) {
        let info = NSPrintInfo.shared.copy() as? NSPrintInfo ?? NSPrintInfo.shared
        info.topMargin = 36
        info.bottomMargin = 36
        info.leftMargin = 36
        info.rightMargin = 36
        info.horizontalPagination = .automatic
        info.verticalPagination = .automatic

        let pageWidth = info.paperSize.width - info.leftMargin - info.rightMargin
        let pageHeight = info.paperSize.height - info.topMargin - info.bottomMargin
        let pages = job.pages(pageWidth: pageWidth, pageHeight: pageHeight)
        let view = TaskListPrintView(
            job: job,
            pages: pages,
            pageSize: NSSize(width: pageWidth, height: pageHeight)
        )

        let operation = NSPrintOperation(view: view, printInfo: info)
        operation.showsProgressPanel = true

        if let window = NSApp.keyWindow ?? NSApp.mainWindow {
            operation.runModal(for: window, delegate: nil, didRun: nil, contextInfo: nil)
        } else {
            _ = operation.run()
        }
    }
}

// MARK: - Options sheet

/// IMP-06: the "print options" panel — pick "Titles Only" or "Titles & Content", then
/// print.
struct TaskListPrintOptionSheet: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss

    @State private var mode: TaskListPrintMode = .titlesAndContent

    private var taskCount: Int {
        TaskListPrintJob.visibleTasks(in: model).count
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text(VeyraL10n.text("print.list.options.title", en: "Print Task List", zh: "打印任务列表"))
                    .font(.system(size: 15, weight: .semibold))

                Text(
                    String(
                        format: VeyraL10n.text(
                            "print.list.options.subtitle.format",
                            en: "%@ · %d tasks",
                            zh: "%@ · %d 个任务"
                        ),
                        TaskListPrintJob.listName(in: model),
                        taskCount
                    )
                )
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            }

            Picker(
                VeyraL10n.text("print.list.mode", en: "Include", zh: "打印内容"),
                selection: $mode
            ) {
                ForEach(TaskListPrintMode.allCases) { mode in
                    Text(mode.localizedTitle).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .accessibilityLabel(Text(VeyraL10n.text("print.list.mode", en: "Include", zh: "打印内容")))

            Divider()

            HStack(spacing: 8) {
                Button(VeyraL10n.text("action.cancel", en: "Cancel", zh: "取消")) {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)

                Spacer()

                Button {
                    printList()
                } label: {
                    Label(
                        VeyraL10n.text("print.list.button", en: "Print…", zh: "打印…"),
                        systemImage: "printer"
                    )
                }
                .buttonStyle(.borderedProminent)
                .tint(VeyraTheme.accent)
            }
        }
        .padding(20)
        .frame(width: 420)
        .background(VeyraTheme.windowBackground)
    }

    private func printList() {
        guard let job = TaskListPrintJob.make(from: model, mode: mode) else { return }
        dismiss()
        // The sheet's window is the print panel's parent, so let the dismissal land
        // before AppKit attaches the panel to whatever is key.
        DispatchQueue.main.async {
            TaskListPrintRunner.print(job)
        }
    }
}
