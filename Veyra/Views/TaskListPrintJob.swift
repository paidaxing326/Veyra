import SwiftUI
import AppKit

// MARK: - Options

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
            VeyraL10n.text("print.mode.titleOnly", en: "Title only", zh: "仅标题")
        case .titlesAndContent:
            VeyraL10n.text("print.mode.titleAndContent", en: "Title & content", zh: "标题+内容")
        }
    }
}

/// A4 (default) or US Letter (§4.3B.3).
enum TaskListPrintPaper: String, CaseIterable, Identifiable {
    case a4
    case letter

    var id: String { rawValue }

    var localizedTitle: String {
        switch self {
        case .a4: "A4"
        case .letter: "Letter"
        }
    }

    /// PostScript points (72 per inch).
    var size: NSSize {
        switch self {
        case .a4: NSSize(width: 595.28, height: 841.89)
        case .letter: NSSize(width: 612, height: 792)
        }
    }
}

enum TaskListPrintOrientation: String, CaseIterable, Identifiable {
    case portrait
    case landscape

    var id: String { rawValue }

    var localizedTitle: String {
        switch self {
        case .portrait: VeyraL10n.text("print.portrait", en: "Portrait", zh: "纵向")
        case .landscape: VeyraL10n.text("print.landscape", en: "Landscape", zh: "横向")
        }
    }
}

/// Everything the options sheet controls (§4.3B.4).
struct TaskListPrintOptions: Equatable {
    var mode: TaskListPrintMode = .titlesAndContent
    /// Default off: a printed list is usually a to-do sheet, not an archive.
    var includeCompleted = false
    /// Only meaningful in the content mode; default on.
    var includeChecklist = true
    var paper: TaskListPrintPaper = .a4
    var orientation: TaskListPrintOrientation = .portrait
}

// MARK: - Layout primitives

/// One paragraph of the printed document, already measured for the page width.
struct TaskListPrintChunk: Equatable {
    let text: NSAttributedString
    let height: CGFloat
}

/// A task (or the document heading) as an atomic block: its paragraphs always start on
/// the same page unless the block alone is taller than a page.
struct TaskListPrintBlock {
    let paragraphs: [TaskListPrintChunk]

    var height: CGFloat { paragraphs.map(\.height).reduce(0, +) }
}

/// One printed page: the paragraphs that land on it, in order.
struct TaskListPrintPage {
    /// One-based, matching `NSPrintOperation.currentPage`.
    let number: Int
    let paragraphs: [TaskListPrintChunk]
    let usedHeight: CGFloat
}

// MARK: - Job

/// IMP-05: a printable snapshot of the task list the user is looking at.
///
/// The job is pure data plus measured attributed paragraphs, so content, pagination and
/// page count can be asserted without opening a print panel. Drawing is a separate
/// `NSView`.
///
/// `@MainActor` because measuring text means driving `NSLayoutManager`.
@MainActor
struct TaskListPrintJob {
    /// Running header height and footer height, in points.
    static let headerHeight: CGFloat = 24
    static let footerHeight: CGFloat = 24
    /// 20 mm, per §4.3B.3.
    static let pageMargin: CGFloat = 56.7

    /// Localised document title ("任务列表").
    let documentTitle: String
    /// The list the tasks were taken from, printed in the running header.
    let listName: String
    /// Read-only scope line in the options sheet ("收件箱", "搜索 …").
    let scopeDescription: String
    /// "12 tasks · Nov 29, 2026".
    let subtitle: String
    let tasks: [TaskItem]
    let options: TaskListPrintOptions
    let checklistByTask: [UUID: [ChecklistItem]]
    let date: Date

    // MARK: Geometry

    var paperSize: NSSize {
        let size = options.paper.size
        return options.orientation == .portrait
            ? size
            : NSSize(width: size.height, height: size.width)
    }

    /// The box text is laid out in: paper minus margins, header and footer.
    var contentSize: NSSize {
        NSSize(
            width: paperSize.width - Self.pageMargin * 2,
            height: paperSize.height - Self.pageMargin * 2 - Self.headerHeight - Self.footerHeight
        )
    }

    // MARK: Content

    /// The document heading plus one block per task.
    func blocks() -> [TaskListPrintBlock] {
        var result: [TaskListPrintBlock] = []

        let heading = NSMutableAttributedString()
        append(
            documentTitle,
            to: heading,
            font: .systemFont(ofSize: 21, weight: .semibold),
            color: .black,
            spacing: 3
        )
        append(
            subtitle,
            to: heading,
            font: .systemFont(ofSize: 10),
            color: .gray,
            spacing: 0
        )
        result.append(TaskListPrintBlock(paragraphs: [chunk(heading)]))

        for task in tasks {
            result.append(block(for: task))
        }

        return result
    }

    /// One task as an atomic block: title first, then (content mode) metadata, notes and
    /// subtasks. Truncation matches §4.3B.5: title 2 lines, notes 8 lines, 10 subtasks.
    private func block(for task: TaskItem) -> TaskListPrintBlock {
        let title = task.title.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolved = title.isEmpty
            ? VeyraL10n.text("detail.untitled", en: "Untitled Task", zh: "未命名任务")
            : title
        let mark = task.isCompleted ? "☑" : "☐"
        let titleColor: NSColor = task.isCompleted ? .gray : .black

        let titleParagraph = NSMutableAttributedString()
        let titleFont = NSFont.systemFont(ofSize: 12, weight: .semibold)
        append(
            "\(mark)  \(TaskListPrintJob.truncated(resolved, font: titleFont, width: contentSize.width - 12, lines: 2))",
            to: titleParagraph,
            font: titleFont,
            color: titleColor,
            spacing: 2
        )

        var paragraphs = [chunk(titleParagraph)]

        // 仅标题 still carries due + priority (§4.3B.2); tags only appear in the
        // content mode, where there is room for them.
        let meta = TaskTextExporter.metadata(task)
            .filter { options.mode == .titlesAndContent || !$0.1.hasPrefix("#") }
            .map { "\($0.0) \($0.1)" }
            .joined(separator: "   ·   ")
        if !meta.isEmpty {
            let paragraph = NSMutableAttributedString()
            append(
                "      \(meta)",
                to: paragraph,
                font: .systemFont(ofSize: 9.5),
                color: .gray,
                spacing: 4
            )
            paragraphs.append(chunk(paragraph))
        }

        // 仅标题 stops here: no notes, no subtasks (§4.3B.2).
        if options.mode == .titlesOnly {
            return TaskListPrintBlock(paragraphs: paragraphs)
        }

        let notes = task.notes.trimmingCharacters(in: .whitespacesAndNewlines)
        if !notes.isEmpty {
            let paragraph = NSMutableAttributedString()
            let notesFont = NSFont.systemFont(ofSize: 10.5)
            append(
                "      \(TaskListPrintJob.truncated(notes, font: notesFont, width: contentSize.width - 14, lines: 8).replacingOccurrences(of: "\n", with: "\n      "))",
                to: paragraph,
                font: notesFont,
                color: .black,
                spacing: 6
            )
            paragraphs.append(chunk(paragraph))
        }

        if options.includeChecklist {
            let items = (checklistByTask[task.id] ?? [])
                .sorted { $0.sortOrder < $1.sortOrder }
            let visible = items.prefix(10)
            for item in visible {
                let paragraph = NSMutableAttributedString()
                append(
                    "      \(item.isCompleted ? "☑" : "☐")  \(item.title)",
                    to: paragraph,
                    font: .systemFont(ofSize: 10.5),
                    color: item.isCompleted ? .gray : .black,
                    spacing: 1
                )
                paragraphs.append(chunk(paragraph))
            }

            if items.count > visible.count {
                let paragraph = NSMutableAttributedString()
                append(
                    "      " + String(
                        format: VeyraL10n.text(
                            "print.moreChecklist",
                            en: "%d more",
                            zh: "还有 %d 项"
                        ),
                        items.count - visible.count
                    ),
                    to: paragraph,
                    font: .systemFont(ofSize: 9.5),
                    color: .gray,
                    spacing: 1
                )
                paragraphs.append(chunk(paragraph))
            }
        }

        // A little air after each task block so consecutive tasks do not read as one.
        if paragraphs.count > 1 {
            paragraphs.append(chunk(spacer(4)))
        }

        return TaskListPrintBlock(paragraphs: paragraphs)
    }

    /// The longest prefix of `text` that still fits in `lines` lines, plus an ellipsis.
    ///
    /// TextKit has no per-paragraph line cap on macOS (`maximumNumberOfLines` belongs to
    /// the container, not the paragraph style), so the cut point is binary-searched with
    /// the same measurement the page layout uses.
    static func truncated(
        _ text: String,
        font: NSFont,
        width: CGFloat,
        lines: Int
    ) -> String {
        func attributed(_ value: String) -> NSAttributedString {
            NSAttributedString(string: value, attributes: [.font: font])
        }

        let lineHeight = font.ascender - font.descender + font.leading
        let maxHeight = lineHeight * CGFloat(lines)

        guard height(of: attributed(text), width: width) > maxHeight else { return text }

        var low = 0
        var high = text.count
        while low < high {
            let middle = (low + high + 1) / 2
            let candidate = String(text.prefix(middle)) + "…"
            if height(of: attributed(candidate), width: width) <= maxHeight {
                low = middle
            } else {
                high = middle - 1
            }
        }

        return String(text.prefix(low)) + "…"
    }

    private func chunk(_ text: NSAttributedString) -> TaskListPrintChunk {
        TaskListPrintChunk(
            text: text,
            height: Self.height(of: text, width: contentSize.width)
        )
    }

    private func spacer(_ points: CGFloat) -> NSAttributedString {
        NSAttributedString(
            string: "\n",
            attributes: [
                .font: NSFont.systemFont(ofSize: points),
                .paragraphStyle: NSMutableParagraphStyle()
            ]
        )
    }

    private func append(
        _ text: String,
        to result: NSMutableAttributedString,
        font: NSFont,
        color: NSColor,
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

    /// Lays `text` out at `width` and returns the height TextKit needs for it.
    ///
    /// Fixed colours on purpose: `labelColor` resolves to white in dark mode, and a
    /// printed page is always white.
    static func height(of text: NSAttributedString, width: CGFloat) -> CGFloat {
        let storage = NSTextStorage(attributedString: text)
        let layoutManager = NSLayoutManager()
        let container = NSTextContainer(
            size: NSSize(width: max(1, width), height: .greatestFiniteMagnitude)
        )
        container.lineFragmentPadding = 0
        storage.addLayoutManager(layoutManager)
        layoutManager.addTextContainer(container)
        // `usedRect` is only valid once the container has been laid out; without this it
        // reports zero and every block would look like it fits on one page.
        layoutManager.ensureLayout(for: container)
        return ceil(layoutManager.usedRect(for: container).height)
    }

    // MARK: Pagination

    /// Splits the blocks into pages.
    ///
    /// A block never straddles a page: when it does not fit the remaining space it moves
    /// to the next page in one piece. A block that is taller than a whole page is split
    /// at paragraph boundaries, and the task title is repeated at the top of every
    /// continuation page so a printed stack stays readable.
    func pages() -> [TaskListPrintPage] {
        Self.paginate(blocks(), pageHeight: contentSize.height)
    }

    /// Splits `blocks` into pages of `pageHeight`.
    ///
    /// Static and block-based so the break rules can be tested with any page height,
    /// including heights small enough to force the "block taller than a page" path.
    static func paginate(
        _ blocks: [TaskListPrintBlock],
        pageHeight: CGFloat
    ) -> [TaskListPrintPage] {
        var pages: [[TaskListPrintChunk]] = [[]]
        var remaining = pageHeight

        func startPage() {
            pages.append([])
            remaining = pageHeight
        }

        for block in blocks {
            if block.height <= remaining {
                pages[pages.count - 1].append(contentsOf: block.paragraphs)
                remaining -= block.height
                continue
            }

            if block.height <= pageHeight {
                if !pages[pages.count - 1].isEmpty { startPage() }
                pages[pages.count - 1].append(contentsOf: block.paragraphs)
                remaining = pageHeight - block.height
                continue
            }

            // Taller than a page: split by paragraph, repeating the title.
            let title = block.paragraphs[0]
            var isFirst = true
            for paragraph in block.paragraphs {
                if paragraph.height > remaining {
                    if !pages[pages.count - 1].isEmpty { startPage() }
                    if !isFirst {
                        pages[pages.count - 1].append(title)
                        remaining -= title.height
                    }
                }
                pages[pages.count - 1].append(paragraph)
                remaining -= paragraph.height
                isFirst = false
            }
        }

        return pages.enumerated().compactMap { index, paragraphs in
            guard !paragraphs.isEmpty else { return nil }
            return TaskListPrintPage(
                number: index + 1,
                paragraphs: paragraphs,
                usedHeight: paragraphs.map(\.height).reduce(0, +)
            )
        }
    }

    func pageCount() -> Int { pages().count }

    /// The date printed in the footer.
    var printDateText: String {
        date.formatted(date: .abbreviated, time: .shortened)
    }

    /// `"Page 1 of 3"` / `"第 1 页 / 共 3 页"`.
    static func pageNumberText(page: Int, total: Int) -> String {
        String(
            format: VeyraL10n.text("print.page", en: "Page %d of %d", zh: "第 %d 页 / 共 %d 页"),
            page,
            total
        )
    }
}

// MARK: - Factory

extension TaskListPrintJob {
    /// Snapshots the current scope with the print options applied.
    @MainActor
    static func make(from model: AppModel, options: TaskListPrintOptions) -> TaskListPrintJob {
        let visible = model.printCandidates(includeCompleted: options.includeCompleted)

        var checklist: [UUID: [ChecklistItem]] = [:]
        for item in model.checklistItems {
            checklist[item.taskID, default: []].append(item)
        }

        let listName = listName(in: model)
        return TaskListPrintJob(
            documentTitle: VeyraL10n.text("print.list.title", en: "Task List", zh: "任务列表"),
            listName: listName,
            scopeDescription: scopeDescription(in: model, fallback: listName),
            subtitle: subtitle(count: visible.count, date: .now),
            tasks: visible,
            options: options,
            checklistByTask: checklist,
            date: .now
        )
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

    /// The read-only scope line of the options sheet: a saved filter or a search says so,
    /// everything else is just the list name.
    @MainActor
    static func scopeDescription(in model: AppModel, fallback: String) -> String {
        if case .search(let query) = model.currentFilter {
            return String(
                format: VeyraL10n.text(
                    "print.scope.search.format",
                    en: "Search: %@",
                    zh: "搜索：%@"
                ),
                query
            )
        }
        return fallback
    }

    static func subtitle(count: Int, date: Date) -> String {
        let countText = String(
            format: VeyraL10n.text("print.list.count.format", en: "%d tasks", zh: "%d 个任务"),
            count
        )
        let dateText = date.formatted(date: .abbreviated, time: .omitted)
        return "\(countText)   ·   \(dateText)"
    }
}

// MARK: - Print view

/// Draws one printed page: running header, the page's paragraphs, footer.
///
/// Every paragraph is drawn inside the rect TextKit measured for it, so the page breaks
/// computed by `pages()` are exactly the breaks the user sees.
private final class TaskListPrintView: NSView {
    private let job: TaskListPrintJob
    private let pages: [TaskListPrintPage]
    private let pageSize: NSSize

    override var isFlipped: Bool { true }
    override var isOpaque: Bool { true }

    init(job: TaskListPrintJob, pages: [TaskListPrintPage], pageSize: NSSize) {
        self.job = job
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

        var y = contentRect.minY
        for paragraph in pages[page - 1].paragraphs {
            paragraph.text.draw(
                with: NSRect(x: 0, y: y, width: contentRect.width, height: paragraph.height),
                options: [.usesLineFragmentOrigin, .usesFontLeading]
            )
            y += paragraph.height
        }
    }

    private var secondaryAttributes: [NSAttributedString.Key: Any] {
        [
            .font: NSFont.systemFont(ofSize: 9),
            .foregroundColor: NSColor.gray
        ]
    }

    private func drawHeader() {
        job.listName.draw(at: NSPoint(x: 0, y: 7), withAttributes: secondaryAttributes)

        let brand = "Veyra" as NSString
        let brandSize = brand.size(withAttributes: secondaryAttributes)
        brand.draw(
            at: NSPoint(x: pageSize.width - brandSize.width, y: 7),
            withAttributes: secondaryAttributes
        )

        NSColor(white: 0.82, alpha: 1).setStroke()
        let rule = NSBezierPath()
        rule.lineWidth = 0.5
        rule.move(to: NSPoint(x: 0, y: TaskListPrintJob.headerHeight - 6))
        rule.line(to: NSPoint(x: pageSize.width, y: TaskListPrintJob.headerHeight - 6))
        rule.stroke()
    }

    /// Left: print date. Centre: page x of y. Right: 本地数据 (§4.3B.3).
    private func drawFooter(page: Int) {
        let baseline = pageSize.height - 16

        job.printDateText.draw(
            at: NSPoint(x: 0, y: baseline),
            withAttributes: secondaryAttributes
        )

        let local = VeyraL10n.text("print.header.local", en: "Local data", zh: "本地数据") as NSString
        let localSize = local.size(withAttributes: secondaryAttributes)
        local.draw(
            at: NSPoint(x: pageSize.width - localSize.width, y: baseline),
            withAttributes: secondaryAttributes
        )

        let number = TaskListPrintJob.pageNumberText(page: page, total: pages.count) as NSString
        let numberSize = number.size(withAttributes: secondaryAttributes)
        number.draw(
            at: NSPoint(x: (pageSize.width - numberSize.width) / 2, y: baseline),
            withAttributes: secondaryAttributes
        )
    }
}

// MARK: - Runner

@MainActor
enum TaskListPrintRunner {
    /// IMP-05: opens the system print panel for `job`.
    static func print(_ job: TaskListPrintJob) {
        let info = NSPrintInfo.shared.copy() as? NSPrintInfo ?? NSPrintInfo.shared
        info.topMargin = TaskListPrintJob.pageMargin
        info.bottomMargin = TaskListPrintJob.pageMargin
        info.leftMargin = TaskListPrintJob.pageMargin
        info.rightMargin = TaskListPrintJob.pageMargin
        info.horizontalPagination = .automatic
        info.verticalPagination = .automatic
        info.paperSize = job.paperSize
        info.orientation = job.options.orientation == .portrait ? .portrait : .landscape

        let contentSize = job.contentSize
        let view = TaskListPrintView(
            job: job,
            pages: job.pages(),
            pageSize: contentSize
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

/// §4.3B.4: scope, mode, include-completed, include-subtasks, paper, orientation and a
/// page estimate before the system print panel opens.
struct TaskListPrintOptionSheet: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss

    @State private var options = TaskListPrintOptions()
    @State private var confirmingManyPages = false

    @MainActor
    private var job: TaskListPrintJob {
        TaskListPrintJob.make(from: model, options: options)
    }

    @MainActor
    private var pageCount: Int {
        job.pageCount()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(VeyraL10n.text("print.title", en: "Print Tasks", zh: "打印任务"))
                    .font(.system(size: 15, weight: .semibold))

                HStack(spacing: 4) {
                    Text(VeyraL10n.text("print.scope", en: "Scope", zh: "范围"))
                        .foregroundStyle(.secondary)
                    Text(job.scopeDescription)
                    Text("·")
                        .foregroundStyle(.tertiary)
                    Text(String(format: "%d", job.tasks.count))
                        .foregroundStyle(.secondary)
                }
                .font(.system(size: 11))
                .lineLimit(1)
            }

            Picker(
                VeyraL10n.text("print.mode", en: "Mode", zh: "模式"),
                selection: $options.mode
            ) {
                ForEach(TaskListPrintMode.allCases) { mode in
                    Text(mode.localizedTitle).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            Toggle(
                VeyraL10n.text("print.includeCompleted", en: "Include completed", zh: "包含已完成"),
                isOn: $options.includeCompleted
            )
            .toggleStyle(.checkbox)
            .font(.system(size: 11))

            Toggle(
                VeyraL10n.text("print.includeChecklist", en: "Include subtasks", zh: "包含子任务"),
                isOn: $options.includeChecklist
            )
            .toggleStyle(.checkbox)
            .font(.system(size: 11))
            .disabled(options.mode == .titlesOnly)

            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(VeyraL10n.text("print.paper", en: "Paper", zh: "纸张"))
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                    Picker("Paper", selection: $options.paper) {
                        ForEach(TaskListPrintPaper.allCases) { paper in
                            Text(paper.localizedTitle).tag(paper)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(width: 150)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(VeyraL10n.text("print.orientation", en: "Orientation", zh: "方向"))
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                    Picker("Orientation", selection: $options.orientation) {
                        ForEach(TaskListPrintOrientation.allCases) { orientation in
                            Text(orientation.localizedTitle).tag(orientation)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(width: 150)
                }
            }

            estimate

            HStack(spacing: 8) {
                Button(VeyraL10n.text("action.cancel", en: "Cancel", zh: "取消")) {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)

                Spacer()

                Button {
                    continuePrinting()
                } label: {
                    Label(
                        VeyraL10n.text("print.continue", en: "Continue…", zh: "继续…"),
                        systemImage: "printer"
                    )
                }
                .buttonStyle(.borderedProminent)
                .tint(VeyraTheme.accent)
                .disabled(job.tasks.isEmpty)
            }
        }
        .padding(20)
        .frame(width: 480)
        .background(VeyraTheme.windowBackground)
        .confirmationDialog(
            String(
                format: VeyraL10n.text(
                    "print.tooMany",
                    en: "This will print about %d pages. Continue?",
                    zh: "将打印约 %d 页，是否继续？"
                ),
                pageCount
            ),
            isPresented: $confirmingManyPages,
            titleVisibility: .visible
        ) {
            Button(VeyraL10n.text("print.continue", en: "Continue…", zh: "继续…")) {
                printJob()
            }
            Button(VeyraL10n.text("action.cancel", en: "Cancel", zh: "取消"), role: .cancel) {}
        }
    }

    @MainActor
    @ViewBuilder
    private var estimate: some View {
        if job.tasks.isEmpty {
            Text(
                VeyraL10n.text(
                    "print.empty",
                    en: "No tasks to print in this scope.",
                    zh: "当前范围没有可打印的任务。"
                )
            )
            .font(.system(size: 11))
            .foregroundStyle(.secondary)
        } else {
            Text(
                String(
                    format: VeyraL10n.text("print.pageEstimate", en: "About %d pages", zh: "约 %d 页"),
                    pageCount
                )
            )
            .font(.system(size: 11))
            .foregroundStyle(.secondary)
        }
    }

    private func continuePrinting() {
        if pageCount > 200 {
            confirmingManyPages = true
            return
        }
        printJob()
    }

    private func printJob() {
        let job = job
        dismiss()
        // The sheet's window is the print panel's parent, so let the dismissal land
        // before AppKit attaches the panel to whatever is key.
        DispatchQueue.main.async {
            TaskListPrintRunner.print(job)
        }
    }
}


// MARK: - AppModel scope

extension AppModel {
    /// The tasks a printout would contain, with the print options applied.
    ///
    /// `filteredTasks` follows the *global* "Show Completed" toggle, but the print
    /// options own that decision, so the filter is evaluated again here.
    @MainActor
    func printCandidates(includeCompleted: Bool) -> [TaskItem] {
        let filter = currentFilter
        // Both archives are all about terminal states, so they opt in regardless.
        let includeCompleted = includeCompleted || filter == .completed || filter == .wontDo

        var result: [TaskItem]
        if case .savedFilter(let id) = filter {
            guard let item = filters.first(where: { $0.id == id }), let rule = item.rule else {
                return []
            }
            result = tasks(matching: rule).filter {
                includeCompleted || (!$0.isCompleted && $0.status != .wontDo)
            }
        } else {
            let snapshots = activeTasks.map(\.snapshot)
            let matching = Set(
                snapshots
                    .filter {
                        TaskFilterEngine.matches(
                            $0,
                            filter: filter,
                            includeCompleted: includeCompleted
                        )
                    }
                    .map(\.id)
            )
            result = activeTasks.filter { matching.contains($0.id) }
        }

        // The Completed archive never repeats abandoned rows (M1.3-B §2.7).
        if filter == .completed {
            result = result.filter { $0.status != .wontDo }
        }

        // Same order as the list: sort snapshots, then reorder the models.
        let sorted = result.map(\.snapshot).sorted { sort.compare($0, $1) }
        let order = Dictionary(
            sorted.enumerated().map { ($1.id, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        return result.sorted { (order[$0.id] ?? 0) < (order[$1.id] ?? 0) }
    }
}


// MARK: - Focus routing

/// Which surface `文件 → 打印…` acts on (§4.3B.2).
///
/// The menu command cannot see SwiftUI focus directly, so the two surfaces report the
/// last one the user worked in: the detail pane sets `.task` when it appears (it only
/// exists while a task is selected) and the list sets `.list` whenever a row is clicked.
/// Without this, ⌘P would print whichever task happened to be selected even while the
/// user is working in the list.
@MainActor
@Observable
final class PrintRouting {
    static let shared = PrintRouting()

    enum Scope: Equatable {
        case list
        case task(UUID)
    }

    /// Observable so the File menu title re-renders as soon as the active surface
    /// changes; a plain static would leave the menu saying "print the list" forever.
    var scope: Scope = .list

    /// The task ⌘P should print, if the detail is the active surface.
    var taskID: UUID? {
        if case .task(let id) = scope { return id }
        return nil
    }
}
