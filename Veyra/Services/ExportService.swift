import Foundation
import AppKit
import UniformTypeIdentifiers

// MARK: - Formats

/// The four user-facing export formats.
public enum ExportFormat: String, CaseIterable, Identifiable, Sendable {
    case markdown
    case csv
    case ical
    case txt

    public var id: String { rawValue }

    var fileExtension: String {
        switch self {
        case .markdown: "md"
        case .csv: "csv"
        case .ical: "ics"
        case .txt: "txt"
        }
    }

    var utType: UTType {
        switch self {
        case .markdown:
            UTType(filenameExtension: "md") ?? .plainText
        case .csv:
            UTType(filenameExtension: "csv") ?? .commaSeparatedText
        case .ical:
            UTType(filenameExtension: "ics") ?? .data
        case .txt:
            .plainText
        }
    }
}

/// Which tasks an export covers.
public enum ExportScope: Hashable, Sendable {
    case all
    case project(UUID)
}

// MARK: - Snapshot

/// A value-type projection of the library used by every renderer.
///
/// Building this once keeps the format-specific code free of SwiftData and makes the
/// preview and the written file agree byte for byte.
public struct ExportSnapshot: Equatable, Sendable {
    public var generatedAt: Date
    public var projects: [ExportProject]
    public var tasks: [ExportTask]

    public init(generatedAt: Date = .now, projects: [ExportProject], tasks: [ExportTask]) {
        self.generatedAt = generatedAt
        self.projects = projects
        self.tasks = tasks
    }
}

public struct ExportProject: Identifiable, Equatable, Sendable {
    /// `nil` is the built-in Inbox.
    public var id: UUID?
    public var name: String
    public var sortOrder: Int
    public var isArchived: Bool
    public var sections: [ExportSection]

    public init(
        id: UUID?,
        name: String,
        sortOrder: Int,
        isArchived: Bool,
        sections: [ExportSection]
    ) {
        self.id = id
        self.name = name
        self.sortOrder = sortOrder
        self.isArchived = isArchived
        self.sections = sections
    }
}

public struct ExportSection: Identifiable, Equatable, Sendable {
    public var id: UUID
    public var name: String
    public var sortOrder: Int
    public var kind: SectionKind

    public init(id: UUID, name: String, sortOrder: Int, kind: SectionKind) {
        self.id = id
        self.name = name
        self.sortOrder = sortOrder
        self.kind = kind
    }
}

public struct ExportChecklistItem: Identifiable, Equatable, Sendable {
    public var id: UUID
    public var title: String
    public var isCompleted: Bool

    public init(id: UUID, title: String, isCompleted: Bool) {
        self.id = id
        self.title = title
        self.isCompleted = isCompleted
    }
}

public struct ExportTask: Identifiable, Equatable, Sendable {
    public var id: UUID
    public var title: String
    public var notes: String
    public var projectID: UUID?
    public var sectionID: UUID?
    public var tags: [String]
    public var priority: Int
    public var isCompleted: Bool
    public var completedAt: Date?
    public var dueDate: Date?
    public var startDate: Date?
    public var isAllDay: Bool
    public var recurrence: RecurrenceRule?
    public var parentID: UUID?
    public var kind: TaskKind
    public var checklist: [ExportChecklistItem]
    public var createdAt: Date
    public var modifiedAt: Date
    public var wontDoAt: Date?
    /// Zero for a top-level task, one for its child, and so on.
    public var depth: Int

    public init(
        id: UUID,
        title: String,
        notes: String,
        projectID: UUID?,
        sectionID: UUID?,
        tags: [String],
        priority: Int,
        isCompleted: Bool,
        completedAt: Date?,
        dueDate: Date?,
        startDate: Date?,
        isAllDay: Bool,
        recurrence: RecurrenceRule?,
        parentID: UUID?,
        kind: TaskKind,
        checklist: [ExportChecklistItem],
        createdAt: Date,
        modifiedAt: Date,
        wontDoAt: Date?,
        depth: Int
    ) {
        self.id = id
        self.title = title
        self.notes = notes
        self.projectID = projectID
        self.sectionID = sectionID
        self.tags = tags
        self.priority = priority
        self.isCompleted = isCompleted
        self.completedAt = completedAt
        self.dueDate = dueDate
        self.startDate = startDate
        self.isAllDay = isAllDay
        self.recurrence = recurrence
        self.parentID = parentID
        self.kind = kind
        self.checklist = checklist
        self.createdAt = createdAt
        self.modifiedAt = modifiedAt
        self.wontDoAt = wontDoAt
        self.depth = depth
    }
}

// MARK: - Service

/// Renders the library to Markdown, CSV, iCal and plain text.
///
/// Everything is derived from an `ExportSnapshot`, so the same snapshot can be
/// previewed and then written without re-reading the store.
@MainActor
public enum ExportService {
    public static let utf8BOM = Data([0xEF, 0xBB, 0xBF])

    // MARK: Snapshot

    /// Collects the tasks in `scope`, including subtasks whose parent is in scope.
    static func snapshot(from model: AppModel, scope: ExportScope) -> ExportSnapshot {
        let allTasks = model.tasks.filter { !$0.isTrashed }
        let selected: [TaskItem]

        switch scope {
        case .all:
            selected = allTasks
        case .project(let projectID):
            var ids = Set(allTasks.filter { $0.projectID == projectID }.map(\.id))
            var changed = true
            while changed {
                changed = false
                for task in allTasks {
                    guard let parentID = task.parentID,
                          ids.contains(parentID),
                          !ids.contains(task.id) else { continue }
                    ids.insert(task.id)
                    changed = true
                }
            }
            selected = allTasks.filter { ids.contains($0.id) }
        }

        let projectItems: [ProjectItem]
        switch scope {
        case .all:
            projectItems = model.projects
        case .project(let projectID):
            projectItems = model.projects.filter { $0.id == projectID }
        }

        let sectionByProject = Dictionary(
            uniqueKeysWithValues: projectItems.map { project in
                (project.id, model.sections(for: project.id))
            }
        )

        let checklistByTask = Dictionary(grouping: model.checklistItems, by: \.taskID)

        let taskByID = Dictionary(uniqueKeysWithValues: selected.map { ($0.id, $0) })
        let children = Dictionary(
            grouping: selected.filter { $0.parentID != nil },
            by: { $0.parentID! }
        )

        func checklist(for task: TaskItem) -> [ExportChecklistItem] {
            (checklistByTask[task.id] ?? [])
                .sorted { ($0.sortOrder, $0.createdAt) < ($1.sortOrder, $1.createdAt) }
                .map { ExportChecklistItem(id: $0.id, title: $0.title, isCompleted: $0.isCompleted) }
        }

        var flattened: [ExportTask] = []
        var visited = Set<UUID>()

        func append(_ task: TaskItem, depth: Int) {
            // A corrupt parent cycle must not hang the export.
            guard visited.insert(task.id).inserted else { return }
            flattened.append(
                ExportTask(
                    id: task.id,
                    title: task.title,
                    notes: task.notes,
                    projectID: task.projectID,
                    sectionID: task.sectionID,
                    tags: task.tags,
                    priority: task.priority,
                    isCompleted: task.isCompleted,
                    completedAt: task.completedAt,
                    dueDate: task.dueDate,
                    startDate: task.startDate,
                    isAllDay: task.isAllDay,
                    recurrence: task.recurrenceRule,
                    parentID: task.parentID,
                    kind: task.kind,
                    checklist: checklist(for: task),
                    createdAt: task.createdAt,
                    modifiedAt: task.modifiedAt,
                    wontDoAt: task.wontDoAt,
                    depth: depth
                )
            )
            for child in (children[task.id] ?? []).sorted(by: taskOrder) {
                append(child, depth: depth + 1)
            }
        }

        let roots = selected
            .filter { task in
                guard let parentID = task.parentID else { return true }
                return taskByID[parentID] == nil
            }
            .sorted(by: taskOrder)

        for root in roots {
            append(root, depth: 0)
        }

        let projects: [ExportProject] = projectItems
            .sorted { lhs, rhs in
                if lhs.sortOrder != rhs.sortOrder { return lhs.sortOrder < rhs.sortOrder }
                return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
            }
            .map { project in
                ExportProject(
                    id: project.id,
                    name: project.name,
                    sortOrder: project.sortOrder,
                    isArchived: project.isArchived,
                    sections: (sectionByProject[project.id] ?? [])
                        .sorted { $0.sortOrder < $1.sortOrder }
                        .map { section in
                            ExportSection(
                                id: section.id,
                                name: section.name,
                                sortOrder: section.sortOrder,
                                kind: section.kind
                            )
                        }
                )
            }

        // The built-in Inbox is always first so the output is stable even when the
        // library only contains tasks with no list.
        var orderedProjects = projects
        if scope == .all, !orderedProjects.contains(where: { $0.id == nil }) {
            orderedProjects.insert(
                ExportProject(id: nil, name: inboxName, sortOrder: -1, isArchived: false, sections: []),
                at: 0
            )
        }

        return ExportSnapshot(generatedAt: .now, projects: orderedProjects, tasks: flattened)
    }

    private static func taskOrder(_ lhs: TaskItem, _ rhs: TaskItem) -> Bool {
        if lhs.sortOrder != rhs.sortOrder { return lhs.sortOrder < rhs.sortOrder }
        if lhs.createdAt != rhs.createdAt { return lhs.createdAt < rhs.createdAt }
        return lhs.id.uuidString < rhs.id.uuidString
    }

    // MARK: Render

    public static func render(_ snapshot: ExportSnapshot, format: ExportFormat) -> String {
        switch format {
        case .markdown: markdown(snapshot)
        case .csv: csv(snapshot)
        case .ical: ical(snapshot)
        case .txt: txt(snapshot)
        }
    }

    /// The bytes written to disk. CSV gets a UTF-8 BOM so Excel opens Chinese
    /// correctly; the other formats are BOM-free.
    public static func data(
        _ snapshot: ExportSnapshot,
        format: ExportFormat
    ) -> Data {
        let text = render(snapshot, format: format)
        let body = Data(text.utf8)
        return format == .csv ? utf8BOM + body : body
    }

    /// First `lineLimit` lines, for the pre-export preview.
    public static func preview(_ text: String, lineLimit: Int = 20) -> String {
        let normalized = text
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
        let lines = normalized.components(separatedBy: "\n")
        return lines.prefix(max(0, lineLimit)).joined(separator: "\n")
    }

    public static func suggestedFileName(for format: ExportFormat, date: Date = .now) -> String {
        let stamp = fileNameDateFormatter.string(from: date)
        return "Veyra-Export-\(stamp).\(format.fileExtension)"
    }

    // MARK: Markdown

    static func markdown(_ snapshot: ExportSnapshot) -> String {
        var lines: [String] = []
        lines.append("# \(VeyraL10n.text("export.md.title", en: "Veyra Tasks", zh: "Veyra 任务"))")
        lines.append("")
        lines.append(
            "> " + String(
                format: VeyraL10n.text(
                    "export.md.exportedAt",
                    en: "Exported %@",
                    zh: "导出时间 %@"
                ),
                isoDateString(snapshot.generatedAt)
            )
        )
        lines.append("")

        for project in snapshot.projects {
            let projectTasks = snapshot.tasks.filter { $0.projectID == project.id }
            if projectTasks.isEmpty { continue }

            var heading = project.name
            if project.isArchived {
                heading += " " + VeyraL10n.text(
                    "export.md.archived",
                    en: "(archived)",
                    zh: "（已归档）"
                )
            }
            lines.append("## \(heading)")
            lines.append("")

            for group in groupedTasks(projectTasks, sections: project.sections) {
                if let section = group.section {
                    lines.append("### \(section.name)")
                    lines.append("")
                }
                for task in group.tasks {
                    appendMarkdown(task, into: &lines)
                }
                lines.append("")
            }
        }

        if snapshot.tasks.isEmpty {
            lines.append(
                VeyraL10n.text(
                    "export.md.empty",
                    en: "No tasks to export.",
                    zh: "没有可导出的任务。"
                )
            )
            lines.append("")
        }

        return lines.joined(separator: "\n")
    }

    private static func appendMarkdown(_ task: ExportTask, into lines: inout [String]) {
        let indent = String(repeating: "  ", count: task.depth)
        let marker = task.isCompleted ? "- [x]" : "- [ ]"
        var line = "\(indent)\(marker) \(task.title)"
        if !task.tags.isEmpty {
            line += "  " + task.tags.map { "#\($0)" }.joined(separator: " ")
        }
        lines.append(line)

        if let due = task.dueDate {
            lines.append(
                "\(indent)  - " + String(
                    format: VeyraL10n.text("export.md.due", en: "due %@", zh: "到期 %@"),
                    isoDateString(due)
                )
            )
        }
        if let completed = task.completedAt {
            lines.append(
                "\(indent)  - " + String(
                    format: VeyraL10n.text(
                        "export.md.completedAt",
                        en: "completed %@",
                        zh: "完成于 %@"
                    ),
                    isoDateString(completed)
                )
            )
        }
        if task.priority > 0 {
            lines.append(
                "\(indent)  - " + String(
                    format: VeyraL10n.text(
                        "export.md.priority",
                        en: "priority %@",
                        zh: "优先级 %@"
                    ),
                    priorityName(task.priority)
                )
            )
        }
        for noteLine in task.notes.components(separatedBy: .newlines) {
            lines.append("\(indent)  > \(noteLine)")
        }
        for item in task.checklist {
            let marker = item.isCompleted ? "x" : " "
            lines.append("\(indent)  - [\(marker)] \(item.title)")
        }
    }

    // MARK: TXT

    static func txt(_ snapshot: ExportSnapshot) -> String {
        var lines: [String] = []
        for project in snapshot.projects {
            let projectTasks = snapshot.tasks.filter { $0.projectID == project.id }
            if projectTasks.isEmpty { continue }

            lines.append(project.name)
            for group in groupedTasks(projectTasks, sections: project.sections) {
                if let section = group.section {
                    lines.append("  \(section.name)")
                }
                for task in group.tasks {
                    let indent = String(repeating: "  ", count: task.depth + 1)
                    let marker = task.isCompleted ? "[x]" : "[ ]"
                    lines.append("\(indent)\(marker) \(task.title)")
                }
            }
            lines.append("")
        }
        return lines.joined(separator: "\n")
    }

    // MARK: CSV

    static let csvHeader = [
        "ID", "Title", "List", "Section", "Tags", "Priority", "Due Date",
        "Start Date", "Completed At", "Recurrence", "Notes", "Is Completed",
        "Parent ID", "Kind", "Created At", "Modified At", "Checklist"
    ]

    static func csv(_ snapshot: ExportSnapshot) -> String {
        let projectNames = Dictionary(
            uniqueKeysWithValues: snapshot.projects.map { ($0.id, $0.name) }
        )
        let sectionNames = Dictionary(
            snapshot.projects.flatMap(\.sections).map { ($0.id, $0.name) },
            uniquingKeysWith: { first, _ in first }
        )

        var lines: [String] = [csvHeader.map(csvEscape).joined(separator: ",")]
        for task in snapshot.tasks {
            let checklist = task.checklist
                .map { "\($0.isCompleted ? "[x]" : "[ ]") \($0.title)" }
                .joined(separator: " | ")

            let fields: [String] = [
                task.id.uuidString,
                task.title,
                task.projectID.flatMap { projectNames[$0] } ?? inboxName,
                task.sectionID.flatMap { sectionNames[$0] } ?? "",
                task.tags.joined(separator: ";"),
                priorityName(task.priority),
                task.dueDate.map(isoDateString) ?? "",
                task.startDate.map(isoDateString) ?? "",
                task.completedAt.map(isoDateString) ?? "",
                task.recurrence.map(rrule) ?? "",
                task.notes,
                task.isCompleted ? "true" : "false",
                task.parentID?.uuidString ?? "",
                task.kind.rawValue,
                isoDateString(task.createdAt),
                isoDateString(task.modifiedAt),
                checklist
            ]
            lines.append(fields.map(csvEscape).joined(separator: ","))
        }
        return lines.joined(separator: "\r\n") + "\r\n"
    }

    static func csvEscape(_ field: String) -> String {
        if field.contains(",") || field.contains("\"") || field.contains("\n") || field.contains("\r") {
            return "\"" + field.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        return field
    }

    // MARK: iCal

    static func ical(_ snapshot: ExportSnapshot) -> String {
        var lines: [String] = [
            "BEGIN:VCALENDAR",
            "VERSION:2.0",
            "PRODID:-//Veyra//Veyra 1.0//EN",
            "CALSCALE:GREGORIAN",
            "METHOD:PUBLISH"
        ]

        for task in snapshot.tasks {
            let hasDate = task.dueDate != nil || task.startDate != nil
            lines.append(hasDate ? "BEGIN:VEVENT" : "BEGIN:VTODO")
            appendICalLine(&lines, "UID:\(icalUID(task.id))")
            appendICalLine(&lines, "DTSTAMP:\(icalDateTime(snapshot.generatedAt))")

            if hasDate {
                appendEventDate(task, into: &lines)
            }

            appendICalLine(&lines, "SUMMARY:\(icalEscape(task.title))")
            if let description = icalDescription(task) {
                appendICalLine(&lines, "DESCRIPTION:\(description)")
            }

            if let recurrence = task.recurrence {
                appendICalLine(&lines, "RRULE:\(rrule(recurrence))")
            }
            if !task.tags.isEmpty {
                appendICalLine(
                    &lines,
                    "CATEGORIES:\(task.tags.map(icalEscape).joined(separator: ","))"
                )
            }
            if task.priority > 0 {
                appendICalLine(&lines, "PRIORITY:\(icalPriority(task.priority))")
            }

            if task.isCompleted, let completed = task.completedAt {
                lines.append("STATUS:COMPLETED")
                appendICalLine(&lines, "COMPLETED:\(icalDateTime(completed))")
            } else if task.wontDoAt != nil {
                lines.append("STATUS:CANCELLED")
            } else {
                lines.append("STATUS:\(hasDate ? "CONFIRMED" : "NEEDS-ACTION")")
            }

            lines.append(hasDate ? "END:VEVENT" : "END:VTODO")
        }

        lines.append("END:VCALENDAR")
        return lines.joined(separator: "\r\n") + "\r\n"
    }

    private static func appendEventDate(_ task: ExportTask, into lines: inout [String]) {
        if task.isAllDay {
            let start = task.startDate ?? task.dueDate ?? task.createdAt
            let end = task.dueDate.flatMap { due in
                due > start ? due : nil
            } ?? start
            appendICalLine(&lines, "DTSTART;VALUE=DATE:\(icalDate(start))")
            appendICalLine(&lines, "DTEND;VALUE=DATE:\(icalDate(nextDay(end)))")
            return
        }

        let start = task.startDate ?? task.dueDate ?? task.createdAt
        let end = task.dueDate.flatMap { due in due > start ? due : nil } ?? start.addingTimeInterval(3600)
        appendICalLine(&lines, "DTSTART:\(icalDateTime(start))")
        appendICalLine(&lines, "DTEND:\(icalDateTime(end))")
    }

    private static func icalDescription(_ task: ExportTask) -> String? {
        var parts: [String] = []
        if !task.notes.isEmpty { parts.append(task.notes) }
        if !task.checklist.isEmpty {
            parts.append(
                task.checklist
                    .map { "\($0.isCompleted ? "[x]" : "[ ]") \($0.title)" }
                    .joined(separator: "\n")
            )
        }
        guard !parts.isEmpty else { return nil }
        return icalEscape(parts.joined(separator: "\n"))
    }

    static func icalUID(_ id: UUID) -> String {
        "\(id.uuidString.lowercased())@veyra.local"
    }

    /// RFC 5545 §3.1: a content line is folded at 75 octets, with continuation
    /// lines prefixed by a space. Backing off to a UTF-8 boundary keeps Chinese
    /// characters intact.
    static func foldICalLine(_ line: String) -> String {
        let bytes = Array(line.utf8)
        guard bytes.count > 75 else { return line }

        var result = ""
        var index = 0
        var first = true
        while index < bytes.count {
            let limit = first ? 75 : 74
            var end = min(index + limit, bytes.count)
            while end > index, end < bytes.count, (bytes[end] & 0xC0) == 0x80 {
                end -= 1
            }
            let chunk = String(decoding: bytes[index..<end], as: UTF8.self)
            result += first ? chunk : "\r\n " + chunk
            first = false
            index = end
        }
        return result
    }

    private static func appendICalLine(_ lines: inout [String], _ line: String) {
        lines.append(foldICalLine(line))
    }

    static func icalEscape(_ text: String) -> String {
        text
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: ";", with: "\\;")
            .replacingOccurrences(of: ",", with: "\\,")
            .replacingOccurrences(of: "\r\n", with: "\\n")
            .replacingOccurrences(of: "\n", with: "\\n")
    }

    static func icalDateTime(_ date: Date) -> String {
        icalUTCFormatter.string(from: date)
    }

    static func icalDate(_ date: Date) -> String {
        icalDateFormatter.string(from: date)
    }

    static func icalPriority(_ priority: Int) -> String {
        switch priority {
        case 3: "1"
        case 2: "5"
        case 1: "7"
        default: "0"
        }
    }

    static func nextDay(_ date: Date) -> Date {
        Calendar.current.date(byAdding: .day, value: 1, to: date) ?? date
    }

    // MARK: RRULE

    /// Maps a `RecurrenceRule` onto the RFC 5545 subset Veyra supports.
    public static func rrule(_ rule: RecurrenceRule) -> String {
        var parts: [String] = []

        switch rule.frequency {
        case .daily: parts.append("FREQ=DAILY")
        case .weekly: parts.append("FREQ=WEEKLY")
        case .monthly: parts.append("FREQ=MONTHLY")
        case .yearly: parts.append("FREQ=YEARLY")
        }
        if rule.interval > 1 { parts.append("INTERVAL=\(rule.interval)") }
        if rule.frequency == .weekly, !rule.weekdays.isEmpty {
            parts.append("BYDAY=\(rule.weekdays.sorted().map(weekdayCode).joined(separator: ","))")
        }
        if rule.frequency == .monthly, !rule.monthDays.isEmpty {
            parts.append("BYMONTHDAY=\(rule.monthDays.sorted().map(String.init).joined(separator: ","))")
        }
        // COUNT and UNTIL are mutually exclusive in RFC 5545; prefer UNTIL when both
        // are present in the stored rule.
        if let until = rule.until {
            parts.append("UNTIL=\(icalDateTime(until))")
        } else if let count = rule.count {
            parts.append("COUNT=\(count)")
        }
        return parts.joined(separator: ";")
    }

    static func weekdayCode(_ weekday: Int) -> String {
        switch weekday {
        case 1: "SU"
        case 2: "MO"
        case 3: "TU"
        case 4: "WE"
        case 5: "TH"
        case 6: "FR"
        case 7: "SA"
        default: "MO"
        }
    }

    // MARK: Shared helpers

    static var inboxName: String {
        VeyraL10n.text("export.inbox", en: "Inbox", zh: "收件箱")
    }

    static func priorityName(_ priority: Int) -> String {
        switch priority {
        case 3: "High"
        case 2: "Medium"
        case 1: "Low"
        default: "None"
        }
    }

    private struct TaskGroup {
        let section: ExportSection?
        let tasks: [ExportTask]
    }

    /// Tasks grouped by section, with the section-less group first. A task pointing
    /// at a section that is not in this project falls back to the section-less group.
    private static func groupedTasks(
        _ tasks: [ExportTask],
        sections: [ExportSection]
    ) -> [TaskGroup] {
        let sectionIDs = Set(sections.map(\.id))
        var bySection: [UUID: [ExportTask]] = [:]
        var unsectioned: [ExportTask] = []

        for task in tasks {
            if let sectionID = task.sectionID, sectionIDs.contains(sectionID) {
                bySection[sectionID, default: []].append(task)
            } else {
                unsectioned.append(task)
            }
        }

        var groups: [TaskGroup] = []
        if !unsectioned.isEmpty { groups.append(TaskGroup(section: nil, tasks: unsectioned)) }
        for section in sections {
            if let tasks = bySection[section.id], !tasks.isEmpty {
                groups.append(TaskGroup(section: section, tasks: tasks))
            }
        }
        return groups
    }

    static func isoDateString(_ date: Date) -> String {
        isoFormatter.string(from: date)
    }

    static let isoFormatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter
    }()

    static let fileNameDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone.current
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    static let icalUTCFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyyMMdd'T'HHmmss'Z'"
        return formatter
    }()

    static let icalDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone.current
        formatter.dateFormat = "yyyyMMdd"
        return formatter
    }()
}
