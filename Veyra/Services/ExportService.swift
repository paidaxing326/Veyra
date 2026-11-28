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

/// Which tasks an export covers (SPRINT_M16 §4.2.2).
public enum ExportScope: Hashable, Sendable {
    case all
    /// The currently selected list.
    case project(UUID)
    /// A folder: every list inside it.
    case projects([UUID])
    /// The currently selected smart list / saved filter.
    case filter(UUID)
    /// Task detail → Export…: one task plus its subtasks.
    case task(UUID)
}

/// Per-export switches (SPRINT_M16 §4.2.2).
public struct ExportOptions: Equatable, Sendable {
    public var includeCompleted: Bool
    public var includeWontDo: Bool
    public var includeNotes: Bool
    public var includeChecklist: Bool
    public var includeNoDate: Bool

    public init(
        includeCompleted: Bool = false,
        includeWontDo: Bool = false,
        includeNotes: Bool = true,
        includeChecklist: Bool = true,
        includeNoDate: Bool = true
    ) {
        self.includeCompleted = includeCompleted
        self.includeWontDo = includeWontDo
        self.includeNotes = includeNotes
        self.includeChecklist = includeChecklist
        self.includeNoDate = includeNoDate
    }
}

// MARK: - Snapshot

/// A value-type projection of the library used by every renderer.
public struct ExportSnapshot: Equatable, Sendable {
    public var generatedAt: Date
    public var projects: [ExportProject]
    public var tasks: [ExportTask]
    public var options: ExportOptions
    /// `repeatFrom == .completionDate` cannot be expressed in iCal; these rules are
    /// exported from their original date and surfaced as a warning.
    public var recurrenceWarnings: Int

    public init(
        generatedAt: Date = .now,
        projects: [ExportProject],
        tasks: [ExportTask],
        options: ExportOptions = ExportOptions(),
        recurrenceWarnings: Int = 0
    ) {
        self.generatedAt = generatedAt
        self.projects = projects
        self.tasks = tasks
        self.options = options
        self.recurrenceWarnings = recurrenceWarnings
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
    public var deletedAt: Date?
    public var reminderOffsets: [Int]
    public var exdates: [Date]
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
        deletedAt: Date? = nil,
        reminderOffsets: [Int] = [],
        exdates: [Date] = [],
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
        self.deletedAt = deletedAt
        self.reminderOffsets = reminderOffsets
        self.exdates = exdates
        self.depth = depth
    }
}

// MARK: - Service

/// Renders the library to Markdown, CSV, iCal and plain text.
@MainActor
public enum ExportService {
    public static let utf8BOM = Data([0xEF, 0xBB, 0xBF])

    // MARK: Snapshot

    static func snapshot(
        from model: AppModel,
        scope: ExportScope,
        options: ExportOptions = ExportOptions()
    ) -> ExportSnapshot {
        let allTasks = model.tasks.filter { !$0.isTrashed }

        func includeDescendants(_ seeds: [TaskItem]) -> [TaskItem] {
            var ids = Set(seeds.map(\.id))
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
            return allTasks.filter { ids.contains($0.id) }
        }

        var selected: [TaskItem]
        switch scope {
        case .all:
            selected = allTasks
        case .project(let projectID):
            selected = includeDescendants(allTasks.filter { $0.projectID == projectID })
        case .projects(let projectIDs):
            let ids = Set(projectIDs)
            selected = includeDescendants(allTasks.filter { ids.contains($0.projectID ?? UUID()) })
        case .filter(let filterID):
            if let filter = model.filters.first(where: { $0.id == filterID }),
               let rule = filter.rule {
                selected = includeDescendants(model.tasks(matching: rule))
            } else {
                selected = []
            }
        case .task(let taskID):
            selected = includeDescendants(allTasks.filter { $0.id == taskID })
        }

        selected = selected.filter { task in
            if !options.includeCompleted, task.isCompleted { return false }
            if !options.includeWontDo, task.wontDoAt != nil { return false }
            if !options.includeNoDate, task.dueDate == nil, task.startDate == nil { return false }
            if !options.includeChecklist, task.parentID != nil { return false }
            return true
        }

        let projectItems: [ProjectItem]
        switch scope {
        case .all:
            projectItems = model.projects
        case .project(let projectID):
            projectItems = model.projects.filter { $0.id == projectID }
        case .projects(let projectIDs):
            let ids = Set(projectIDs)
            projectItems = model.projects.filter { ids.contains($0.id) }
        case .filter, .task:
            let ids = Set(selected.compactMap(\.projectID))
            projectItems = model.projects.filter { ids.contains($0.id) }
        }

        let sectionByProject = Dictionary(
            projectItems.map { project in
                (project.id, model.sections(for: project.id))
            },
            uniquingKeysWith: { first, _ in first }
        )

        let checklistByTask = options.includeChecklist
            ? Dictionary(grouping: model.checklistItems, by: \.taskID)
            : [:]

        let exdateByTask = Dictionary(
            grouping: model.repeatExceptions.filter { $0.kind == .exdate },
            by: \.taskID
        )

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
                    deletedAt: task.deletedAt,
                    reminderOffsets: task.effectiveReminderOffsets,
                    exdates: (exdateByTask[task.id] ?? []).map(\.originalDate).sorted(),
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

        let sortedProjects = projectItems.sorted { lhs, rhs in
            if lhs.sortOrder != rhs.sortOrder { return lhs.sortOrder < rhs.sortOrder }
            return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
        }
        var orderedProjects: [ExportProject] = sortedProjects.map { project in
            let sections = (sectionByProject[project.id] ?? [])
                .sorted { $0.sortOrder < $1.sortOrder }
                .map { section in
                    ExportSection(
                        id: section.id,
                        name: section.name,
                        sortOrder: section.sortOrder,
                        kind: section.kind
                    )
                }
            return ExportProject(
                id: project.id,
                name: project.name,
                sortOrder: project.sortOrder,
                isArchived: project.isArchived,
                sections: sections
            )
        }

        let needsInbox = scope == .all || selected.contains { $0.projectID == nil }
        if needsInbox, !orderedProjects.contains(where: { $0.id == nil }) {
            orderedProjects.insert(
                ExportProject(id: nil, name: inboxName, sortOrder: -1, isArchived: false, sections: []),
                at: 0
            )
        }

        let recurrenceWarnings = selected.filter {
            $0.recurrenceRule?.repeatFrom == .completionDate
        }.count

        return ExportSnapshot(
            generatedAt: .now,
            projects: orderedProjects,
            tasks: flattened,
            options: options,
            recurrenceWarnings: recurrenceWarnings
        )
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

    // MARK: CSV

    /// SPRINT_M16 §4.2.3: exactly 16 columns in this order.
    public static let csvHeader = [
        "id", "title", "notes", "status", "priority", "due_date", "start_date",
        "all_day", "project", "section", "tags", "checklist", "recurrence",
        "completed_at", "created_at", "modified_at"
    ]

    static func csv(_ snapshot: ExportSnapshot) -> String {
        let projectNames = Dictionary(
            snapshot.projects.map { ($0.id, $0.name) },
            uniquingKeysWith: { first, _ in first }
        )
        let sectionNames = Dictionary(
            snapshot.projects.flatMap(\.sections).map { ($0.id, $0.name) },
            uniquingKeysWith: { first, _ in first }
        )

        var lines: [String] = [csvHeader.joined(separator: ",")]
        for task in snapshot.tasks {
            let checklist = snapshot.options.includeChecklist
                ? task.checklist
                    .map { "\($0.isCompleted ? "[x]" : "[ ]") \($0.title)" }
                    .joined(separator: ";")
                : ""

            let fields: [String] = [
                task.id.uuidString,
                task.title,
                snapshot.options.includeNotes ? task.notes : "",
                statusString(task),
                String(task.priority),
                task.dueDate.map { exportDateString($0, allDay: task.isAllDay) } ?? "",
                task.startDate.map { exportDateString($0, allDay: task.isAllDay) } ?? "",
                task.isAllDay ? "true" : "false",
                task.projectID.flatMap { projectNames[$0] } ?? "",
                task.sectionID.flatMap { sectionNames[$0] } ?? "",
                task.tags.joined(separator: ";"),
                checklist,
                task.recurrence.map { rrule($0, anchor: task.dueDate ?? task.startDate) } ?? "",
                task.completedAt.map(isoDateString) ?? "",
                isoDateString(task.createdAt),
                isoDateString(task.modifiedAt)
            ]
            lines.append(fields.map(csvEscape).joined(separator: ","))
        }
        return lines.joined(separator: "\n") + "\n"
    }

    public static func csvEscape(_ field: String) -> String {
        if field.contains(",") || field.contains("\"") || field.contains("\n") || field.contains("\r") {
            return "\"" + field.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        return field
    }

    static func statusString(_ task: ExportTask) -> String {
        if task.deletedAt != nil { return "trashed" }
        if task.isCompleted { return "completed" }
        if task.wontDoAt != nil { return "wont_do" }
        return "normal"
    }

    /// Parses enough RFC 4180 CSV for a preview table (quoted commas/quotes, not
    /// embedded newlines).
    static func parseCSV(_ text: String, limit: Int = 20) -> [[String]] {
        var lines = Array(
            text
                .replacingOccurrences(of: "\r\n", with: "\n")
                .replacingOccurrences(of: "\r", with: "\n")
                .components(separatedBy: "\n")
                .prefix(max(0, limit))
        )
        if lines.last?.isEmpty == true {
            lines.removeLast()
        }

        var rows: [[String]] = []
        for line in lines {
            var fields: [String] = []
            var field = ""
            var inQuotes = false
            var index = line.startIndex

            while index < line.endIndex {
                let character = line[index]
                if inQuotes {
                    if character == "\"" {
                        let next = line.index(after: index)
                        if next < line.endIndex, line[next] == "\"" {
                            field.append("\"")
                            index = next
                        } else {
                            inQuotes = false
                        }
                    } else {
                        field.append(character)
                    }
                } else if character == "\"" {
                    inQuotes = true
                } else if character == "," {
                    fields.append(field)
                    field = ""
                } else {
                    field.append(character)
                }
                index = line.index(after: index)
            }
            fields.append(field)
            rows.append(fields)
        }
        return rows
    }

    // MARK: iCal

    static func ical(_ snapshot: ExportSnapshot) -> String {
        let tzid = TimeZone.current.identifier.isEmpty ? "UTC" : TimeZone.current.identifier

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
                appendEventDate(task, tzid: tzid, into: &lines)
            }

            appendICalLine(&lines, "SUMMARY:\(icalEscape(task.title))")
            if let description = icalDescription(task, options: snapshot.options) {
                appendICalLine(&lines, "DESCRIPTION:\(description)")
            }

            if task.isCompleted, let completed = task.completedAt {
                lines.append("STATUS:COMPLETED")
                appendICalLine(&lines, "COMPLETED:\(icalDateTime(completed))")
            } else if task.wontDoAt != nil {
                lines.append("STATUS:CANCELLED")
            } else {
                lines.append("STATUS:NEEDS-ACTION")
            }

            if task.priority > 0 {
                appendICalLine(&lines, "PRIORITY:\(icalPriority(task.priority))")
            }
            if !task.tags.isEmpty {
                appendICalLine(
                    &lines,
                    "CATEGORIES:\(task.tags.map(icalEscape).joined(separator: ","))"
                )
            }
            if let recurrence = task.recurrence {
                appendICalLine(
                    &lines,
                    "RRULE:\(rrule(recurrence, anchor: task.dueDate ?? task.startDate))"
                )
            }
            for exdate in task.exdates {
                appendICalLine(&lines, exdateLine(exdate, allDay: task.isAllDay, tzid: tzid))
            }
            for offset in task.reminderOffsets {
                appendValarm(&lines, title: task.title, offsetMinutes: offset)
            }

            lines.append(hasDate ? "END:VEVENT" : "END:VTODO")
        }

        lines.append("END:VCALENDAR")
        return lines.joined(separator: "\r\n") + "\r\n"
    }

    private static func appendEventDate(_ task: ExportTask, tzid: String, into lines: inout [String]) {
        if task.isAllDay {
            let start = task.startDate ?? task.dueDate ?? task.createdAt
            let end = task.dueDate.flatMap { due in due > start ? due : nil } ?? start
            appendICalLine(&lines, "DTSTART;VALUE=DATE:\(icalDate(start))")
            appendICalLine(&lines, "DTEND;VALUE=DATE:\(icalDate(nextDay(end)))")
            return
        }

        let start = task.startDate ?? task.dueDate ?? task.createdAt
        appendICalLine(&lines, "DTSTART;TZID=\(tzid):\(icalLocalDateTime(start))")

        // SPRINT §4.2.4: due-only tasks omit DTEND; with a start date, DTEND=dueDate.
        if let due = task.dueDate, task.startDate != nil, due > start {
            appendICalLine(&lines, "DTEND;TZID=\(tzid):\(icalLocalDateTime(due))")
        }
    }

    private static func exdateLine(_ date: Date, allDay: Bool, tzid: String) -> String {
        allDay
            ? "EXDATE;VALUE=DATE:\(icalDate(date))"
            : "EXDATE;TZID=\(tzid):\(icalLocalDateTime(date))"
    }

    private static func appendValarm(_ lines: inout [String], title: String, offsetMinutes: Int) {
        lines.append("BEGIN:VALARM")
        lines.append("ACTION:DISPLAY")
        appendICalLine(&lines, "DESCRIPTION:\(icalEscape(title))")
        let trigger = offsetMinutes >= 0 ? "-PT\(offsetMinutes)M" : "PT\(-offsetMinutes)M"
        lines.append("TRIGGER:\(trigger)")
        lines.append("END:VALARM")
    }

    private static func icalDescription(_ task: ExportTask, options: ExportOptions) -> String? {
        var parts: [String] = []
        if options.includeNotes, !task.notes.isEmpty { parts.append(task.notes) }
        if options.includeChecklist, !task.checklist.isEmpty {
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

    static func icalEscape(_ text: String) -> String {
        text
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: ";", with: "\\;")
            .replacingOccurrences(of: ",", with: "\\,")
            .replacingOccurrences(of: "\r\n", with: "\\n")
            .replacingOccurrences(of: "\n", with: "\\n")
    }

    static func icalDateTime(_ date: Date) -> String {
        utcDateTimeFormatter.string(from: date)
    }

    static func icalLocalDateTime(_ date: Date) -> String {
        icalLocalFormatter.string(from: date)
    }

    static func icalDate(_ date: Date) -> String {
        icalDateFormatter.string(from: date)
    }

    static func icalPriority(_ priority: Int) -> String {
        switch priority {
        case 3: "1"
        case 2: "5"
        case 1: "9"
        default: "0"
        }
    }

    static func nextDay(_ date: Date) -> Date {
        Calendar.current.date(byAdding: .day, value: 1, to: date) ?? date
    }

    // MARK: RRULE

    /// Maps a `RecurrenceRule` onto the RFC 5545 subset Veyra supports.
    public static func rrule(_ rule: RecurrenceRule, anchor: Date? = nil) -> String {
        var parts: [String] = []

        switch rule.frequency {
        case .daily: parts.append("FREQ=DAILY")
        case .weekly: parts.append("FREQ=WEEKLY")
        case .monthly: parts.append("FREQ=MONTHLY")
        case .yearly: parts.append("FREQ=YEARLY")
        }
        parts.append("INTERVAL=\(rule.interval)")
        if rule.frequency == .weekly, !rule.weekdays.isEmpty {
            parts.append("BYDAY=\(rule.weekdays.sorted().map(weekdayCode).joined(separator: ","))")
        }
        if rule.frequency == .monthly {
            // Day-of-month wins if both modes are stored (SPRINT §4.2.4 precedence).
            if !rule.monthDays.isEmpty {
                parts.append("BYMONTHDAY=\(rule.monthDays.sorted().map(String.init).joined(separator: ","))")
            } else if let weekday = rule.monthlyWeekday,
                      let ordinal = rule.monthlyWeekdayOrdinal {
                parts.append("BYDAY=\(ordinal)\(weekdayCode(weekday))")
            }
        }
        if rule.frequency == .yearly {
            if let anchor {
                let components = Calendar.current.dateComponents([.month, .day], from: anchor)
                if let month = components.month { parts.append("BYMONTH=\(month)") }
                if let day = components.day { parts.append("BYMONTHDAY=\(day)") }
            } else if !rule.monthDays.isEmpty {
                parts.append("BYMONTHDAY=\(rule.monthDays.sorted().map(String.init).joined(separator: ","))")
            }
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

    // MARK: Markdown

    static func markdown(_ snapshot: ExportSnapshot) -> String {
        var lines: [String] = []

        for (projectIndex, project) in snapshot.projects.enumerated() {
            if projectIndex > 0 { lines.append("") }
            lines.append("# \(project.name)")

            let projectTasks = snapshot.tasks.filter { $0.projectID == project.id }
            if projectTasks.isEmpty {
                lines.append("")
                lines.append("_（空）_")
                continue
            }

            let active = projectTasks.filter { !$0.isCompleted && $0.wontDoAt == nil }
            let sectionIDs = Set(project.sections.map(\.id))
            let unsectioned = active.filter { task in
                guard let sectionID = task.sectionID else { return true }
                return !sectionIDs.contains(sectionID)
            }

            var sectionGroups: [(name: String, tasks: [ExportTask])] = []
            if !unsectioned.isEmpty {
                sectionGroups.append((unassignedName, unsectioned))
            }
            for section in project.sections {
                sectionGroups.append((section.name, active.filter { $0.sectionID == section.id }))
            }

            if sectionGroups.isEmpty {
                lines.append("")
                lines.append("_（空）_")
            } else {
                for (groupIndex, group) in sectionGroups.enumerated() {
                    if groupIndex > 0 || !lines.isEmpty { lines.append("") }
                    lines.append("## \(group.name)")
                    if group.tasks.isEmpty {
                        lines.append("")
                        lines.append("_（空）_")
                    } else {
                        for task in group.tasks {
                            appendMarkdown(task, into: &lines, options: snapshot.options)
                        }
                    }
                }
            }

            let completed = snapshot.options.includeCompleted
                ? projectTasks.filter(\.isCompleted)
                : []
            if !completed.isEmpty {
                lines.append("")
                lines.append("## \(completedName)")
                for task in completed {
                    appendMarkdown(task, into: &lines, options: snapshot.options)
                }
            }

            let wontDo = snapshot.options.includeWontDo
                ? projectTasks.filter { $0.wontDoAt != nil }
                : []
            if !wontDo.isEmpty {
                lines.append("")
                lines.append("## \(wontDoName)")
                for task in wontDo {
                    appendMarkdown(task, into: &lines, options: snapshot.options)
                }
            }
        }

        return lines.joined(separator: "\n")
    }

    private static func appendMarkdown(
        _ task: ExportTask,
        into lines: inout [String],
        options: ExportOptions
    ) {
        let indent = String(repeating: "  ", count: task.depth)
        let marker = task.isCompleted ? "x" : " "
        var line = "\(indent)- [\(marker)] "
        if let prefix = priorityPrefix(task.priority) {
            line += prefix + " "
        }
        line += task.title

        var metadata: [String] = []
        if let due = dueText(task) { metadata.append(due) }
        if let completed = completedText(task) { metadata.append(completed) }
        if let tags = tagText(task.tags) { metadata.append(tags) }
        if !metadata.isEmpty {
            line += " · " + metadata.joined(separator: " · ")
        }
        lines.append(line)

        if options.includeNotes, !task.notes.isEmpty {
            for noteLine in task.notes.components(separatedBy: .newlines) {
                lines.append("\(indent)  \(noteLine)")
            }
        }
        if options.includeChecklist {
            for item in task.checklist {
                let itemMarker = item.isCompleted ? "x" : " "
                lines.append("\(indent)  - [\(itemMarker)] \(item.title)")
            }
        }
    }

    // MARK: TXT

    static func txt(_ snapshot: ExportSnapshot) -> String {
        var lines: [String] = []

        for (projectIndex, project) in snapshot.projects.enumerated() {
            if projectIndex > 0 { lines.append("") }
            lines.append(project.name)

            let projectTasks = snapshot.tasks.filter { $0.projectID == project.id }
            if projectTasks.isEmpty {
                lines.append("    _（空）_")
                continue
            }

            let active = projectTasks.filter { !$0.isCompleted && $0.wontDoAt == nil }
            let sectionIDs = Set(project.sections.map(\.id))
            let unsectioned = active.filter { task in
                guard let sectionID = task.sectionID else { return true }
                return !sectionIDs.contains(sectionID)
            }

            var sectionGroups: [(name: String, tasks: [ExportTask])] = []
            if !unsectioned.isEmpty {
                sectionGroups.append((unassignedName, unsectioned))
            }
            for section in project.sections {
                sectionGroups.append((section.name, active.filter { $0.sectionID == section.id }))
            }

            if sectionGroups.isEmpty {
                lines.append("    _（空）_")
            } else {
                for group in sectionGroups {
                    lines.append("  \(group.name)")
                    if group.tasks.isEmpty {
                        lines.append("    _（空）_")
                    } else {
                        for task in group.tasks {
                            appendTXT(task, into: &lines, options: snapshot.options)
                        }
                    }
                }
            }

            let completed = snapshot.options.includeCompleted
                ? projectTasks.filter(\.isCompleted)
                : []
            if !completed.isEmpty {
                lines.append("  \(completedName)")
                for task in completed {
                    appendTXT(task, into: &lines, options: snapshot.options)
                }
            }

            let wontDo = snapshot.options.includeWontDo
                ? projectTasks.filter { $0.wontDoAt != nil }
                : []
            if !wontDo.isEmpty {
                lines.append("  \(wontDoName)")
                for task in wontDo {
                    appendTXT(task, into: &lines, options: snapshot.options)
                }
            }
        }

        return lines.joined(separator: "\n")
    }

    private static func appendTXT(
        _ task: ExportTask,
        into lines: inout [String],
        options: ExportOptions
    ) {
        let indent = String(repeating: "    ", count: task.depth + 1)
        let marker = task.isCompleted ? "x" : " "

        var line = "\(indent)[\(marker)] "
        if let prefix = priorityPrefix(task.priority) {
            line += prefix + " "
        }
        line += task.title

        var metadata: [String] = []
        if let due = dueText(task) {
            metadata.append(due.replacingOccurrences(of: "📅 ", with: ""))
        }
        if let completed = completedText(task) {
            metadata.append(completed.replacingOccurrences(of: "✅ ", with: ""))
        }
        if let tags = tagText(task.tags) { metadata.append(tags) }
        if !metadata.isEmpty {
            line += " | " + metadata.joined(separator: " | ")
        }
        lines.append(line)

        if options.includeNotes, !task.notes.isEmpty {
            for noteLine in task.notes.components(separatedBy: .newlines) {
                lines.append("\(indent)    \(noteLine)")
            }
        }
        if options.includeChecklist {
            for item in task.checklist {
                let itemMarker = item.isCompleted ? "x" : " "
                lines.append("\(indent)    [\(itemMarker)] \(item.title)")
            }
        }
    }

    // MARK: iCal folding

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

    // MARK: Shared helpers

    static var inboxName: String {
        VeyraL10n.text("export.inbox", en: "Inbox", zh: "收件箱")
    }

    static var unassignedName: String {
        VeyraL10n.text("export.section.unassigned", en: "Ungrouped", zh: "未分组")
    }

    static var completedName: String {
        VeyraL10n.text("export.section.completed", en: "Completed", zh: "已完成")
    }

    static var wontDoName: String {
        VeyraL10n.text("export.section.wontDo", en: "Won't Do", zh: "已放弃")
    }

    static func priorityLabel(_ priority: Int) -> String {
        switch priority {
        case 3: String(localized: "priority.high")
        case 2: String(localized: "priority.medium")
        case 1: String(localized: "priority.low")
        default: String(localized: "priority.none")
        }
    }

    static func priorityPrefix(_ priority: Int) -> String? {
        priority > 0 ? "[\(priorityLabel(priority))]" : nil
    }

    static func tagText(_ tags: [String]) -> String? {
        guard !tags.isEmpty else { return nil }
        return tags.map { "#" + $0.replacingOccurrences(of: " ", with: "-") }.joined(separator: " ")
    }

    static func dueText(_ task: ExportTask) -> String? {
        guard let due = task.dueDate else { return nil }
        if task.isAllDay { return "📅 \(dateOnlyString(due))" }
        return "📅 \(dateTimeString(due))"
    }

    static func completedText(_ task: ExportTask) -> String? {
        guard let completed = task.completedAt else { return nil }
        return "✅ \(dateOnlyString(completed))"
    }

    static func exportDateString(_ date: Date, allDay: Bool) -> String {
        allDay ? dateOnlyString(date) : dateTimeString(date)
    }

    static func isoDateString(_ date: Date) -> String {
        dateTimeString(date)
    }

    static func dateOnlyString(_ date: Date) -> String {
        localDateFormatter.string(from: date)
    }

    static func dateTimeString(_ date: Date) -> String {
        localDateTimeFormatter.string(from: date)
    }

    private struct TaskGroup {
        let section: ExportSection?
        let tasks: [ExportTask]
    }

    /// Tasks grouped by section, with the section-less group first.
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

    static let localDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone.current
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    static let localDateTimeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone.current
        formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ssZZZZZ"
        return formatter
    }()

    static let utcDateTimeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyyMMdd'T'HHmmss'Z'"
        return formatter
    }()

    static let icalLocalFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone.current
        formatter.dateFormat = "yyyyMMdd'T'HHmmss"
        return formatter
    }()

    static let icalDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone.current
        formatter.dateFormat = "yyyyMMdd"
        return formatter
    }()

    static let fileNameDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone.current
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()
}
