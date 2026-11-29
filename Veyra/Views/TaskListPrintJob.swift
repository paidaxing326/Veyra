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

// MARK: - Source

/// A `Sendable` snapshot of everything the background layout needs.
///
/// The store objects (`TaskItem`, `ChecklistItem`) are main-actor bound, so the job
/// copies the printable facts out of them on the main actor and the layout task only
/// ever sees plain values. Strings that need localisation are resolved here too, so the
/// background thread never touches `VeyraL10n` or a SwiftData model.
struct TaskListPrintSource: Sendable {
    struct Task: Sendable {
        struct Subtask: Sendable {
            let title: String
            let isCompleted: Bool
        }

        let id: UUID
        let title: String
        let isCompleted: Bool
        /// Already localised `"截止 … · 优先级 …"`.
        let metaLine: String
        let notes: String
        let subtasks: [Subtask]
    }

    let documentTitle: String
    let subtitle: String
    let listName: String
    let scopeDescription: String
    let printDateText: String
    let tasks: [Task]
    let options: TaskListPrintOptions
}

// MARK: - Layout

/// The measured result of a layout pass: pages, and the geometry they were measured at.
///
/// `@unchecked Sendable` because it holds `NSAttributedString`s that were produced on a
/// background thread and are never mutated again — the value is handed to the main actor
/// exactly once and only read afterwards.
struct TaskListPrintLayout: @unchecked Sendable {
    let pages: [TaskListPrintPage]
    /// The blocks the pages were cut from; kept so callers (and tests) can inspect what
    /// a single task contributed.
    let blocks: [TaskListPrintBlock]
    let pageSize: NSSize
    let listName: String
    let printDateText: String

    var pageCount: Int { pages.count }

    /// Measures and paginates `source` off the main actor.
    ///
    /// Every call builds its own `NSTextStorage` / `NSLayoutManager` /
    /// `NSTextContainer`, so nothing is shared with the UI thread (TextKit is not
    /// thread-safe, but it is safe as long as each thread owns its objects).
    ///
    /// - Parameters:
    ///   - progress: called with `(pagesSoFar, estimatedTotalPages)` after each block.
    ///   - isCancelled: polled between blocks; a cancelled layout throws and returns nothing.
    static func make(
        source: TaskListPrintSource,
        contentWidth: CGFloat,
        pageHeight: CGFloat,
        progress: @escaping @Sendable (Int, Int) -> Void = { _, _ in },
        isCancelled: @escaping @Sendable () -> Bool = { false }
    ) throws -> TaskListPrintLayout {
        let estimatedPages = max(1, Int((Double(source.tasks.count) / 10).rounded(.up)))
        let measurer = TextMeasurer(width: contentWidth)
        let blocks = try blocks(
            from: source,
            measurer: measurer,
            estimatedPages: estimatedPages,
            progress: progress,
            isCancelled: isCancelled
        )
        let pages = paginate(blocks, pageHeight: pageHeight)
        return TaskListPrintLayout(
            pages: pages,
            blocks: blocks,
            pageSize: NSSize(width: contentWidth, height: pageHeight),
            listName: source.listName,
            printDateText: source.printDateText
        )
    }

    private static func blocks(
        from source: TaskListPrintSource,
        measurer: TextMeasurer,
        estimatedPages: Int,
        progress: @escaping @Sendable (Int, Int) -> Void,
        isCancelled: @escaping @Sendable () -> Bool
    ) throws -> [TaskListPrintBlock] {
        var result: [TaskListPrintBlock] = [heading(source, measurer: measurer)]
        progress(result.count, estimatedPages)

        for (index, task) in source.tasks.enumerated() {
            if isCancelled() { throw CancellationError() }
            result.append(block(for: task, in: source, measurer: measurer))
            if index % 50 == 0 {
                // Coarse page estimate: one block per page at worst, ten per page at best.
                progress(max(1, result.count / 10), estimatedPages)
            }
        }

        return result
    }

    private static func heading(
        _ source: TaskListPrintSource,
        measurer: TextMeasurer
    ) -> TaskListPrintBlock {
        let heading = NSMutableAttributedString()
        append(
            source.documentTitle,
            to: heading,
            font: .systemFont(ofSize: 21, weight: .semibold),
            color: .black,
            spacing: 3
        )
        append(
            source.subtitle,
            to: heading,
            font: .systemFont(ofSize: 10),
            color: .gray,
            spacing: 0
        )
        return TaskListPrintBlock(paragraphs: [chunk(heading, measurer: measurer)])
    }

    /// One task as an atomic block: title first, then (content mode) metadata, notes and
    /// subtasks. Truncation matches §4.3B.5: title 2 lines, notes 8 lines, 10 subtasks.
    private static func block(
        for task: TaskListPrintSource.Task,
        in source: TaskListPrintSource,
        measurer: TextMeasurer
    ) -> TaskListPrintBlock {
        let mark = task.isCompleted ? "☑" : "☐"
        let titleColor: NSColor = task.isCompleted ? .gray : .black

        let titleParagraph = NSMutableAttributedString()
        let titleFont = NSFont.systemFont(ofSize: 12, weight: .semibold)
        append(
            "\(mark)  \(truncated(task.title, font: titleFont, measurer: measurer, width: measurer.width - 12, lines: 2))",
            to: titleParagraph,
            font: titleFont,
            color: titleColor,
            spacing: 2
        )

        var paragraphs = [chunk(titleParagraph, measurer: measurer)]

        // 仅标题 keeps the due date and priority, but not the tags (§4.3B.2).
        let meta = task.metaLine
            .split(separator: "·")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { source.options.mode == .titlesAndContent || !$0.hasPrefix("#") }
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
            paragraphs.append(chunk(paragraph, measurer: measurer))
        }

        // 仅标题 stops here: no notes, no subtasks (§4.3B.2).
        if source.options.mode == .titlesOnly {
            return TaskListPrintBlock(paragraphs: paragraphs)
        }

        if !task.notes.isEmpty {
            let paragraph = NSMutableAttributedString()
            let notesFont = NSFont.systemFont(ofSize: 10.5)
            append(
                "      \(truncated(task.notes, font: notesFont, measurer: measurer, width: measurer.width - 14, lines: 8).replacingOccurrences(of: "\n", with: "\n      "))",
                to: paragraph,
                font: notesFont,
                color: .black,
                spacing: 6
            )
            paragraphs.append(chunk(paragraph, measurer: measurer))
        }

        if source.options.includeChecklist {
            let visible = task.subtasks.prefix(10)
            for item in visible {
                let paragraph = NSMutableAttributedString()
                append(
                    "      \(item.isCompleted ? "☑" : "☐")  \(item.title)",
                    to: paragraph,
                    font: .systemFont(ofSize: 10.5),
                    color: item.isCompleted ? .gray : .black,
                    spacing: 1
                )
                paragraphs.append(chunk(paragraph, measurer: measurer))
            }

            if task.subtasks.count > visible.count {
                let paragraph = NSMutableAttributedString()
                append(
                    "      " + String(
                        format: VeyraL10n.text(
                            "print.moreChecklist",
                            en: "%d more",
                            zh: "还有 %d 项"
                        ),
                        task.subtasks.count - visible.count
                    ),
                    to: paragraph,
                    font: .systemFont(ofSize: 9.5),
                    color: .gray,
                    spacing: 1
                )
                paragraphs.append(chunk(paragraph, measurer: measurer))
            }
        }

        // A little air after each block so consecutive tasks do not read as one.
        if paragraphs.count > 1 {
            paragraphs.append(chunk(spacer(4), measurer: measurer))
        }

        return TaskListPrintBlock(paragraphs: paragraphs)
    }

    private static func chunk(_ text: NSAttributedString, measurer: TextMeasurer) -> TaskListPrintChunk {
        TaskListPrintChunk(text: text, height: measurer.height(of: text))
    }

    private static func spacer(_ points: CGFloat) -> NSAttributedString {
        NSAttributedString(
            string: "\n",
            attributes: [
                .font: NSFont.systemFont(ofSize: points),
                .paragraphStyle: NSMutableParagraphStyle()
            ]
        )
    }

    private static func append(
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

    /// The longest prefix of `text` that still fits in `lines` lines, plus an ellipsis.
    ///
    /// TextKit has no per-paragraph line cap on macOS (`maximumNumberOfLines` belongs to
    /// the container, not the paragraph style), so the cut point is binary-searched with
    /// the same measurement the page layout uses.
    static func truncated(
        _ text: String,
        font: NSFont,
        measurer: TextMeasurer,
        width: CGFloat,
        lines: Int
    ) -> String {
        func attributed(_ value: String) -> NSAttributedString {
            NSAttributedString(string: value, attributes: [.font: font])
        }

        let lineHeight = font.ascender - font.descender + font.leading
        let maxHeight = lineHeight * CGFloat(lines)

        guard measurer.height(of: attributed(text)) > maxHeight else { return text }

        var low = 0
        var high = text.count
        while low < high {
            let middle = (low + high + 1) / 2
            let candidate = String(text.prefix(middle)) + "…"
            if measurer.height(of: attributed(candidate)) <= maxHeight {
                low = middle
            } else {
                high = middle - 1
            }
        }

        return String(text.prefix(low)) + "…"
    }

    /// Lays `text` out at `width` and returns the height TextKit needs for it.
    ///
    /// For one-off measurements only: every call builds a fresh TextKit stack, which is
    /// far too slow to do per paragraph (a 2k-task list took two minutes that way).
    /// Layout passes share a `TextMeasurer` instead.
    static func height(of text: NSAttributedString, width: CGFloat) -> CGFloat {
        TextMeasurer(width: width).height(of: text)
    }

    // MARK: Pagination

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
}

/// One reusable TextKit stack for a whole layout pass.
///
/// `NSTextStorage` + `NSLayoutManager` + `NSTextContainer` are expensive to create and
/// not thread-safe, so each layout pass owns exactly one and never shares it. Replacing
/// the storage's text between measurements keeps the per-paragraph cost to a layout
/// instead of an object graph.
final class TextMeasurer {
    let width: CGFloat

    private let storage = NSTextStorage()
    private let layoutManager = NSLayoutManager()
    private let container: NSTextContainer

    init(width: CGFloat) {
        self.width = max(1, width)
        container = NSTextContainer(
            size: NSSize(width: self.width, height: .greatestFiniteMagnitude)
        )
        container.lineFragmentPadding = 0
        storage.addLayoutManager(layoutManager)
        layoutManager.addTextContainer(container)
    }

    func height(of text: NSAttributedString) -> CGFloat {
        storage.setAttributedString(text)
        // `usedRect` is only valid once the container has been laid out; without this it
        // reports zero and every block would look like it fits on one page.
        layoutManager.ensureLayout(for: container)
        return ceil(layoutManager.usedRect(for: container).height)
    }
}

// MARK: - Job

/// IMP-05: a printable snapshot of the task list the user is looking at.
///
/// The job holds the `Sendable` snapshot plus the page geometry; the expensive part
/// (building and measuring attributed strings) happens in `TaskListPrintLayout.make`,
/// which can run on a background task.
@MainActor
struct TaskListPrintJob {
    /// Running header height and footer height, in points.
    static let headerHeight: CGFloat = 24
    static let footerHeight: CGFloat = 24
    /// 20 mm, per §4.3B.3.
    static let pageMargin: CGFloat = 56.7

    let source: TaskListPrintSource

    var options: TaskListPrintOptions { source.options }
    var tasks: [TaskListPrintSource.Task] { source.tasks }
    var listName: String { source.listName }
    var scopeDescription: String { source.scopeDescription }
    var printDateText: String { source.printDateText }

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

    // MARK: Layout

    /// Synchronous layout — tests, and the rare caller that already knows the scope is
    /// small. The sheet uses `layout(progress:)` instead.
    func layoutNow() -> TaskListPrintLayout {
        try! TaskListPrintLayout.make(
            source: source,
            contentWidth: contentSize.width,
            pageHeight: contentSize.height
        )
    }

    /// Lays the document out on a background task, reporting progress and honouring
    /// cancellation. `nil` when the layout was cancelled or failed.
    func layout(
        progress: @escaping @Sendable (Int, Int) -> Void
    ) async -> TaskListPrintLayout? {
        let source = self.source
        let width = contentSize.width
        let height = contentSize.height

        let detached = Task.detached(priority: .userInitiated) {
            try? TaskListPrintLayout.make(
                source: source,
                contentWidth: width,
                pageHeight: height,
                progress: progress,
                isCancelled: { Task.isCancelled }
            )
        }

        // Detached tasks do not inherit cancellation, so forward the caller's cancel to
        // the worker; otherwise cancelling the sheet would leave the layout running.
        return await withTaskCancellationHandler {
            await detached.value
        } onCancel: {
            detached.cancel()
        }
    }

    // MARK: Factory

    /// Snapshots the current scope with the print options applied.
    static func make(from model: AppModel, options: TaskListPrintOptions) -> TaskListPrintJob {
        let visible = model.printCandidates(includeCompleted: options.includeCompleted)
        let listName = listName(in: model)

        let tasks: [TaskListPrintSource.Task] = visible.map { task in
            let metaLine = TaskTextExporter.metadata(task)
                .map { "\($0.0) \($0.1)" }
                .joined(separator: "   ·   ")

            let checklist = model.subtasks(of: task).map {
                TaskListPrintSource.Task.Subtask(
                    title: $0.title,
                    isCompleted: $0.isCompleted
                )
            }

            let title = task.title.trimmingCharacters(in: .whitespacesAndNewlines)
            return TaskListPrintSource.Task(
                id: task.id,
                title: title.isEmpty
                    ? VeyraL10n.text("detail.untitled", en: "Untitled Task", zh: "未命名任务")
                    : title,
                isCompleted: task.isCompleted,
                metaLine: metaLine,
                notes: task.notes.trimmingCharacters(in: .whitespacesAndNewlines),
                subtasks: checklist
            )
        }

        let source = TaskListPrintSource(
            documentTitle: VeyraL10n.text("print.list.title", en: "Task List", zh: "任务列表"),
            subtitle: subtitle(count: tasks.count, date: .now),
            listName: listName,
            scopeDescription: scopeDescription(in: model, fallback: listName),
            printDateText: Date.now.formatted(date: .abbreviated, time: .shortened),
            tasks: tasks,
            options: options
        )
        return TaskListPrintJob(source: source)
    }

    /// Mirrors `TaskListView.listTitle`, which is `private` to that file.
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

    /// `"Page 1 of 3"` / `"第 1 页 / 共 3 页"`.
    static func pageNumberText(page: Int, total: Int) -> String {
        String(
            format: VeyraL10n.text("print.page", en: "Page %d of %d", zh: "第 %d 页 / 共 %d 页"),
            page,
            total
        )
    }
}

// MARK: - Print view

/// Draws one printed page: running header, the page's paragraphs, footer.
///
/// Every paragraph is drawn inside the rect TextKit measured for it, so the page breaks
/// computed by the layout are exactly the breaks the user sees.
private final class TaskListPrintView: NSView {
    private let layout: TaskListPrintLayout
    private let pageSize: NSSize

    override var isFlipped: Bool { true }
    override var isOpaque: Bool { true }

    init(layout: TaskListPrintLayout) {
        self.layout = layout
        self.pageSize = layout.pageSize
        super.init(frame: NSRect(origin: .zero, size: layout.pageSize))
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override func knowsPageRange(_ range: NSRangePointer) -> Bool {
        range.pointee = NSRange(location: 1, length: max(1, layout.pageCount))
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

        guard layout.pages.indices.contains(page - 1) else { return }

        var y = TaskListPrintJob.headerHeight
        for paragraph in layout.pages[page - 1].paragraphs {
            paragraph.text.draw(
                with: NSRect(x: 0, y: y, width: pageSize.width, height: paragraph.height),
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
        layout.listName.draw(at: NSPoint(x: 0, y: 7), withAttributes: secondaryAttributes)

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

        layout.printDateText.draw(
            at: NSPoint(x: 0, y: baseline),
            withAttributes: secondaryAttributes
        )

        let local = VeyraL10n.text("print.header.local", en: "Local data", zh: "本地数据") as NSString
        let localSize = local.size(withAttributes: secondaryAttributes)
        local.draw(
            at: NSPoint(x: pageSize.width - localSize.width, y: baseline),
            withAttributes: secondaryAttributes
        )

        let number = TaskListPrintJob.pageNumberText(page: page, total: layout.pageCount) as NSString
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
    /// IMP-05: opens the system print panel for an already-laid-out document.
    static func print(_ layout: TaskListPrintLayout) {
        let info = NSPrintInfo.shared.copy() as? NSPrintInfo ?? NSPrintInfo.shared
        info.topMargin = TaskListPrintJob.pageMargin
        info.bottomMargin = TaskListPrintJob.pageMargin
        info.leftMargin = TaskListPrintJob.pageMargin
        info.rightMargin = TaskListPrintJob.pageMargin
        info.horizontalPagination = .automatic
        info.verticalPagination = .automatic
        info.paperSize = NSSize(
            width: layout.pageSize.width + TaskListPrintJob.pageMargin * 2,
            height: layout.pageSize.height + TaskListPrintJob.pageMargin * 2
            + TaskListPrintJob.headerHeight + TaskListPrintJob.footerHeight
        )

        let view = TaskListPrintView(layout: layout)
        let operation = NSPrintOperation(view: view, printInfo: info)
        operation.showsProgressPanel = true

        if let window = NSApp.keyWindow ?? NSApp.mainWindow {
            operation.runModal(for: window, delegate: nil, didRun: nil, contextInfo: nil)
        } else {
            _ = operation.run()
        }
    }
}

// MARK: - Layout model

/// Runs the layout off the main actor and exposes progress for the options sheet.
///
/// Cancelled layouts leave nothing behind: the detached task throws, `pages` stays `nil`
/// and no print panel can open.
@MainActor
@Observable
final class PrintLayoutModel {
    private(set) var layout: TaskListPrintLayout?
    private(set) var pagesDone = 0
    private(set) var estimatedPages = 1
    private(set) var isRunning = false

    private var task: Task<Void, Never>?

    func start(_ job: TaskListPrintJob) {
        cancel()
        layout = nil
        pagesDone = 0
        estimatedPages = max(1, Int((Double(job.tasks.count) / 10).rounded(.up)))
        isRunning = true

        task = Task { [weak self] in
            let result = await job.layout { [weak self] pages, estimate in
                Task { @MainActor [weak self] in
                    self?.pagesDone = pages
                    self?.estimatedPages = estimate
                }
            }
            self?.layout = result
            self?.isRunning = false
        }
    }

    func cancel() {
        task?.cancel()
        task = nil
        isRunning = false
    }
}

// MARK: - Options sheet

/// §4.3B.4: scope, mode, include-completed, include-subtasks, paper, orientation, a page
/// estimate, and the layout progress for large scopes.
struct TaskListPrintOptionSheet: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss

    @State private var options = TaskListPrintOptions()
    @State private var layoutModel = PrintLayoutModel()
    @State private var confirmingManyPages = false

    private var job: TaskListPrintJob {
        TaskListPrintJob.make(from: model, options: options)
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

            status

            HStack(spacing: 8) {
                Button(VeyraL10n.text("action.cancel", en: "Cancel", zh: "取消")) {
                    layoutModel.cancel()
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)

                Spacer()

                if layoutModel.isRunning {
                    Button(VeyraL10n.text("print.stop", en: "Stop", zh: "停止")) {
                        layoutModel.cancel()
                    }
                }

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
                .disabled(layoutModel.layout == nil)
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
                layoutModel.layout?.pageCount ?? 0
            ),
            isPresented: $confirmingManyPages,
            titleVisibility: .visible
        ) {
            Button(VeyraL10n.text("print.continue", en: "Continue…", zh: "继续…")) {
                printLayout()
            }
            Button(VeyraL10n.text("action.cancel", en: "Cancel", zh: "取消"), role: .cancel) {}
        }
        .onAppear { layoutModel.start(job) }
        .onChange(of: options) { _, _ in layoutModel.start(job) }
        .onDisappear { layoutModel.cancel() }
    }

    @ViewBuilder
    private var status: some View {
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
        } else if layoutModel.isRunning {
            VStack(alignment: .leading, spacing: 4) {
                ProgressView(value: Double(layoutModel.pagesDone), total: Double(max(1, layoutModel.estimatedPages)))
                Text(
                    String(
                        format: VeyraL10n.text(
                            "print.layingOut.format",
                            en: "Laying out page %d of about %d…",
                            zh: "正在排版第 %d 页，约 %d 页…"
                        ),
                        layoutModel.pagesDone,
                        layoutModel.estimatedPages
                    )
                )
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
            }
        } else if let layout = layoutModel.layout {
            Text(
                String(
                    format: VeyraL10n.text("print.pageEstimate", en: "About %d pages", zh: "约 %d 页"),
                    layout.pageCount
                )
            )
            .font(.system(size: 11))
            .foregroundStyle(.secondary)
        }
    }

    private func continuePrinting() {
        guard let layout = layoutModel.layout else { return }
        if layout.pageCount > 200 {
            confirmingManyPages = true
            return
        }
        printLayout()
    }

    private func printLayout() {
        guard let layout = layoutModel.layout else { return }
        dismiss()
        // The sheet's window is the print panel's parent, so let the dismissal land
        // before AppKit attaches the panel to whatever is key.
        DispatchQueue.main.async {
            TaskListPrintRunner.print(layout)
        }
    }
}

// MARK: - AppModel scope

extension AppModel {
    /// The tasks a printout would contain, with the print options applied.
    ///
    /// `filteredTasks` follows the *global* "Show Completed" toggle, but the print
    /// options own that decision, so the filter is evaluated again here.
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

/// What `文件 → 打印…` will print, derived from the surface the user is working in.
enum PrintTarget: Equatable {
    case list
    case task(UUID)
}

/// Which surface `文件 → 打印…` acts on (§4.3B.2).
///
/// Both panes report focus here: the list whenever it is focused or a row is clicked, the
/// detail whenever one of its fields is focused. `@Observable` so the File menu title
/// re-renders as soon as the active surface changes.
@MainActor
@Observable
final class PrintRouting {
    static let shared = PrintRouting()

    enum Scope: Equatable {
        case list
        case task(UUID)
    }

    var scope: Scope = .list

    /// The decision both the menu title and ⌘P use, so the label can never disagree with
    /// what the command does. A scope pointing at a task that no longer exists falls back
    /// to the list.
    nonisolated static func target(
        scope: Scope,
        hasTask: (UUID) -> Bool
    ) -> PrintTarget {
        if case .task(let id) = scope, hasTask(id) {
            return .task(id)
        }
        return .list
    }

    /// The task ⌘P should print, if the detail is the active surface.
    var taskID: UUID? {
        if case .task(let id) = scope { return id }
        return nil
    }
}
