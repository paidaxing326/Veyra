import Foundation
import SwiftData
import UniformTypeIdentifiers

// MARK: - Kinds and options

/// The two importable formats (SPRINT_M16 §4.3).
public enum ImportKind: String, Sendable, CaseIterable, Identifiable {
    case csv
    case ical

    public var id: String { rawValue }

    public var fileExtension: String {
        self == .csv ? "csv" : "ics"
    }

    public var utType: UTType {
        self == .csv
            ? (UTType(filenameExtension: "csv") ?? .commaSeparatedText)
            : (UTType(filenameExtension: "ics") ?? .calendarEvent)
    }

    public var titleKey: String {
        self == .csv ? "import.csv.title" : "import.ical.title"
    }
}

/// Text encoding of the source file. Detection order is BOM → strict UTF-8 → GB18030
/// (§4.3.2 step 2); UTF-16 is accepted because Excel emits it for some locales.
public enum ImportTextEncoding: String, Sendable, CaseIterable, Identifiable {
    case utf8
    case utf8BOM
    case gb18030
    case utf16

    public var id: String { rawValue }

    public var localizationKey: String {
        switch self {
        case .utf8: "import.encoding.utf8"
        case .utf8BOM: "import.encoding.utf8BOM"
        case .gb18030: "import.encoding.gb18030"
        case .utf16: "import.encoding.utf16"
        }
    }

    public var displayName: String {
        ImportService.localized(localizationKey)
    }
}

/// How an existing task with the same natural key is treated (§4.3.4).
public enum ImportConflictStrategy: String, Sendable, CaseIterable, Identifiable {
    /// Skip records whose key already exists. The default.
    case skipDuplicates
    /// Update the fields of the existing task.
    case overwrite
    /// Always insert a new task, even when the key already exists.
    case createNew

    public var id: String { rawValue }

    public var localizationKey: String {
        switch self {
        case .skipDuplicates: "import.conflict.skip"
        case .overwrite: "import.conflict.overwrite"
        case .createNew: "import.conflict.create"
        }
    }
}

/// Day/month ambiguity resolution for `MM/dd` vs `dd/MM` sources (§4.3.7).
public enum ImportDateOrder: String, Sendable, CaseIterable, Identifiable {
    case monthFirst
    case dayFirst

    public var id: String { rawValue }

    public var localizationKey: String {
        self == .monthFirst ? "import.dateOrder.monthFirst" : "import.dateOrder.dayFirst"
    }
}

/// One mappable Veyra column. The enum order is the picker order in the mapping UI.
public enum ImportField: String, Sendable, CaseIterable, Identifiable {
    case title
    case notes
    case status
    case priority
    case dueDate
    case startDate
    case allDay
    case project
    case section
    case tags
    case checklist
    case recurrence
    case completedAt
    case createdAt
    case modifiedAt
    case parentID
    case id

    public var id: String { rawValue }

    public var isRequired: Bool { self == .title }

    /// The canonical header `ExportService` writes, so a Veyra CSV round-trips.
    public var csvHeader: String {
        switch self {
        case .title: "title"
        case .notes: "notes"
        case .status: "status"
        case .priority: "priority"
        case .dueDate: "due_date"
        case .startDate: "start_date"
        case .allDay: "all_day"
        case .project: "project"
        case .section: "section"
        case .tags: "tags"
        case .checklist: "checklist"
        case .recurrence: "recurrence"
        case .completedAt: "completed_at"
        case .createdAt: "created_at"
        case .modifiedAt: "modified_at"
        case .parentID: "parent_id"
        case .id: "id"
        }
    }

    public var localizationKey: String { "import.field.\(rawValue)" }

    /// User-facing column name (localized).
    public var displayName: String { ImportService.localized(localizationKey) }

    /// Header aliases, matched after `normalizeHeader`. The canonical header always
    /// matches too because it is normalized the same way (§4.3.2 step 3).
    var aliases: [String] {
        switch self {
        case .title:
            ["title", "标题", "subject", "task", "任务", "任务名", "任务标题", "summary", "name"]
        case .notes:
            ["notes", "note", "备注", "description", "描述", "说明"]
        case .dueDate:
            ["duedate", "due", "截止日期", "date", "截止", "deadline", "到期日", "到期时间"]
        case .startDate:
            ["startdate", "start", "开始日期", "开始时间", "开始"]
        case .priority:
            ["priority", "优先级", "重要性"]
        case .project:
            ["project", "清单", "list", "列表", "清单名", "projectname"]
        case .section:
            ["section", "分组", "小节", "板块", "sectionname"]
        case .tags:
            ["tags", "tag", "标签", "labels", "分类"]
        case .status:
            ["status", "状态"]
        case .completedAt:
            ["completedat", "completed", "完成时间", "完成日期", "完成于"]
        case .recurrence:
            ["recurrence", "rrule", "重复", "重复规则"]
        case .allDay:
            ["allday", "全天", "是否全天"]
        case .checklist:
            ["checklist", "检查项", "子任务", "checklistitems", "检查清单"]
        case .createdAt:
            ["createdat", "创建时间", "创建日期"]
        case .modifiedAt:
            ["modifiedat", "修改时间", "更新时间"]
        case .parentID:
            ["parentid", "parent", "父任务", "父任务id", "parenttaskid"]
        case .id:
            ["id", "uuid", "taskid", "任务id", "编号"]
        }
    }
}

/// Stable reason codes so tests can assert on a reason without depending on copy.
public enum ImportIssueCode: String, Sendable, Equatable {
    case missingTitle
    case missingSummary
    case invalidDate
    case invalidPriority
    case invalidStatus
    case invalidBool
    case invalidRecurrence
    case unsupportedRecurrence
    case invalidID
    case duplicateID
    case missingParent
    case circularReference
    case missingTimezone
    case emptyFile
    case noEvents
}

/// One problem found in a row. Errors block the row; warnings keep it importable.
public struct ImportIssue: Identifiable, Sendable, Equatable, Hashable {
    public enum Severity: String, Sendable, Equatable {
        case error
        case warning
    }

    public var id: UUID
    /// 1-based physical line for CSV, 1-based event index for iCal.
    public var row: Int
    public var column: String?
    public var code: ImportIssueCode
    public var reason: String
    public var rawValue: String
    public var severity: Severity

    public init(
        id: UUID = UUID(),
        row: Int,
        column: String? = nil,
        code: ImportIssueCode,
        reason: String,
        rawValue: String = "",
        severity: Severity = .error
    ) {
        self.id = id
        self.row = row
        self.column = column
        self.code = code
        self.reason = reason
        self.rawValue = rawValue
        self.severity = severity
    }
}

/// A parsed subtask/checklist entry.
public struct ImportChecklistItem: Identifiable, Sendable, Equatable, Hashable {
    public var id: UUID
    public var title: String
    public var isCompleted: Bool

    public init(id: UUID = UUID(), title: String, isCompleted: Bool = false) {
        self.id = id
        self.title = title
        self.isCompleted = isCompleted
    }
}

/// Terminal state plus "trashed", which is a flag rather than a `TaskStatus` case.
public enum ImportStatus: String, Sendable, Equatable {
    case normal
    case completed
    case wontDo
    case trashed
}

// MARK: - Source file

/// A decoded source file, ready to analyze. `delimiter` is `nil` when CSV detection
/// could not pick one and the user has to choose.
public struct ImportSource: Sendable {
    public var kind: ImportKind
    public var fileName: String
    public var fileSize: Int
    public var encoding: ImportTextEncoding
    public var text: String
    public var delimiter: Character?

    public init(
        kind: ImportKind,
        fileName: String,
        fileSize: Int,
        encoding: ImportTextEncoding,
        text: String,
        delimiter: Character? = nil
    ) {
        self.kind = kind
        self.fileName = fileName
        self.fileSize = fileSize
        self.encoding = encoding
        self.text = text
        self.delimiter = delimiter
    }
}

// MARK: - CSV table

/// One parsed data row plus the physical line it started on.
public struct CSVRow: Sendable, Equatable {
    public var line: Int
    public var fields: [String]

    public init(line: Int, fields: [String]) {
        self.line = line
        self.fields = fields
    }
}

/// The result of an RFC 4180 parse: header row plus every data row.
public struct CSVTable: Sendable, Equatable {
    public var headers: [String]
    public var rows: [CSVRow]
    public var delimiter: Character

    public init(headers: [String], rows: [CSVRow], delimiter: Character) {
        self.headers = headers
        self.rows = rows
        self.delimiter = delimiter
    }
}

// MARK: - Mapping

/// Field → CSV column index. A column maps to at most one field.
public struct ImportMapping: Sendable, Equatable {
    public var columns: [ImportField: Int]

    public init(columns: [ImportField: Int] = [:]) {
        self.columns = columns
    }

    public subscript(field: ImportField) -> Int? { columns[field] }

    public var isTitleMapped: Bool { columns[.title] != nil }

    /// Builds the mapping from a per-header-index selection (`nil` = ignore column).
    public init(selections: [ImportField?]) {
        var columns: [ImportField: Int] = [:]
        for (index, field) in selections.enumerated() {
            guard let field, columns[field] == nil else { continue }
            columns[field] = index
        }
        self.columns = columns
    }

    /// Per-header-index form, convenient for a SwiftUI `Picker` per row.
    public var selections: [ImportField?] {
        guard !columns.isEmpty else { return [] }
        let count = (columns.values.max() ?? -1) + 1
        var result = [ImportField?](repeating: nil, count: max(0, count))
        for (field, index) in columns where index >= 0 && index < count {
            result[index] = field
        }
        return result
    }
}

// MARK: - Records and plans

/// One fully parsed row/event, ready to become a `TaskItem`.
public struct ImportRecord: Identifiable, Sendable, Equatable {
    public var id: UUID
    /// `true` when the file carried an ID/UID; identity then wins over the natural key.
    public var hasExplicitID: Bool
    public var row: Int
    public var title: String
    public var notes: String
    public var status: ImportStatus
    public var priority: Int
    public var dueDate: Date?
    public var startDate: Date?
    public var isAllDay: Bool
    public var projectName: String?
    public var sectionName: String?
    public var tags: [String]
    public var checklist: [ImportChecklistItem]
    public var recurrence: RecurrenceRule?
    public var exdates: [Date]
    public var reminderOffsets: [Int]
    public var completedAt: Date?
    public var createdAt: Date?
    public var modifiedAt: Date?
    public var parentID: UUID?
    public var issues: [ImportIssue]

    public init(
        id: UUID = UUID(),
        hasExplicitID: Bool = false,
        row: Int,
        title: String,
        notes: String = "",
        status: ImportStatus = .normal,
        priority: Int = 0,
        dueDate: Date? = nil,
        startDate: Date? = nil,
        isAllDay: Bool = false,
        projectName: String? = nil,
        sectionName: String? = nil,
        tags: [String] = [],
        checklist: [ImportChecklistItem] = [],
        recurrence: RecurrenceRule? = nil,
        exdates: [Date] = [],
        reminderOffsets: [Int] = [],
        completedAt: Date? = nil,
        createdAt: Date? = nil,
        modifiedAt: Date? = nil,
        parentID: UUID? = nil,
        issues: [ImportIssue] = []
    ) {
        self.id = id
        self.hasExplicitID = hasExplicitID
        self.row = row
        self.title = title
        self.notes = notes
        self.status = status
        self.priority = priority
        self.dueDate = dueDate
        self.startDate = startDate
        self.isAllDay = isAllDay
        self.projectName = projectName
        self.sectionName = sectionName
        self.tags = tags
        self.checklist = checklist
        self.recurrence = recurrence
        self.exdates = exdates
        self.reminderOffsets = reminderOffsets
        self.completedAt = completedAt
        self.createdAt = createdAt
        self.modifiedAt = modifiedAt
        self.parentID = parentID
        self.issues = issues
    }

    public var hasErrors: Bool { issues.contains { $0.severity == .error } }

    /// `(title, dueDate, project)` natural key (§4.3.2 step 6).
    public var naturalKey: String {
        ImportService.naturalKey(title: title, dueDate: dueDate, projectName: projectName)
    }
}

/// A record whose key already exists in the library.
public struct ImportConflict: Identifiable, Sendable, Equatable {
    public var id: UUID { recordID }
    public var recordID: UUID
    public var existingID: UUID
    public var key: String

    public init(recordID: UUID, existingID: UUID, key: String) {
        self.recordID = recordID
        self.existingID = existingID
        self.key = key
    }
}

/// Everything the wizard needs between "file chosen" and "import confirmed".
public struct ImportPlan: Sendable {
    public var kind: ImportKind
    public var fileName: String
    public var encoding: ImportTextEncoding
    public var delimiter: Character?
    public var headers: [String]
    public var mapping: ImportMapping
    public var dateOrder: ImportDateOrder
    public var records: [ImportRecord]
    public var conflicts: [ImportConflict]
    /// File-level issues (bad header, empty calendar, …).
    public var fileIssues: [ImportIssue]
    public var downgradedCount: Int

    public init(
        kind: ImportKind,
        fileName: String,
        encoding: ImportTextEncoding,
        delimiter: Character? = nil,
        headers: [String] = [],
        mapping: ImportMapping = ImportMapping(),
        dateOrder: ImportDateOrder = .monthFirst,
        records: [ImportRecord] = [],
        conflicts: [ImportConflict] = [],
        fileIssues: [ImportIssue] = [],
        downgradedCount: Int = 0
    ) {
        self.kind = kind
        self.fileName = fileName
        self.encoding = encoding
        self.delimiter = delimiter
        self.headers = headers
        self.mapping = mapping
        self.dateOrder = dateOrder
        self.records = records
        self.conflicts = conflicts
        self.fileIssues = fileIssues
        self.downgradedCount = downgradedCount
    }

    public var totalRows: Int { records.count }

    public var validRecords: [ImportRecord] { records.filter { !$0.hasErrors } }

    public var errorCount: Int {
        fileIssues.filter { $0.severity == .error }.count
            + records.reduce(0) { $0 + $1.issues.filter { $0.severity == .error }.count }
    }

    public var warningCount: Int {
        fileIssues.filter { $0.severity == .warning }.count
            + records.reduce(0) { $0 + $1.issues.filter { $0.severity == .warning }.count }
    }

    public var conflictCount: Int { conflicts.count }

    /// Rows that carry at least one error (a row may carry several issues).
    public var invalidRowCount: Int { records.filter(\.hasErrors).count }

    /// Every issue, file-level first, then row order. Capped at 50 by `displayIssues`.
    public var issues: [ImportIssue] {
        fileIssues + records.flatMap(\.issues)
    }

    /// The report shows at most 50 entries (§4.3.5).
    public var displayIssues: [ImportIssue] { Array(issues.prefix(50)) }

    public func hasConflict(for recordID: UUID) -> Bool {
        conflicts.contains { $0.recordID == recordID }
    }
}

/// Execution switches chosen on the confirmation step.
public struct ImportOptions: Sendable, Equatable {
    public var strategy: ImportConflictStrategy
    public var skipInvalidRows: Bool

    public init(
        strategy: ImportConflictStrategy = .skipDuplicates,
        skipInvalidRows: Bool = false
    ) {
        self.strategy = strategy
        self.skipInvalidRows = skipInvalidRows
    }
}

/// Outcome of one import run.
public struct ImportReport: Sendable, Equatable {
    public var created: Int
    public var updated: Int
    public var skipped: Int
    public var errors: Int
    public var warnings: Int
    public var issues: [ImportIssue]
    public var createdProjects: [String]
    public var createdTags: [String]
    public var snapshotURL: URL?
    public var downgraded: Int
    public var wasRolledBack: Bool

    public init(
        created: Int,
        updated: Int,
        skipped: Int,
        errors: Int,
        warnings: Int,
        issues: [ImportIssue],
        createdProjects: [String] = [],
        createdTags: [String] = [],
        snapshotURL: URL? = nil,
        downgraded: Int = 0,
        wasRolledBack: Bool = false
    ) {
        self.created = created
        self.updated = updated
        self.skipped = skipped
        self.errors = errors
        self.warnings = warnings
        self.issues = issues
        self.createdProjects = createdProjects
        self.createdTags = createdTags
        self.snapshotURL = snapshotURL
        self.downgraded = downgraded
        self.wasRolledBack = wasRolledBack
    }

    /// Imported = created + updated (§4.3.2 step 7).
    public var imported: Int { created + updated }
}

// MARK: - Errors

public enum ImportError: Error, Equatable {
    case emptyFile
    case tooLarge
    case encodingUndetectable
    case delimiterUndetectable
    case missingHeader
    case missingTitleColumn
    case noEvents
    case validationBlocked(errorCount: Int)
    case cancelled
    case snapshotFailed(String)
    case writeFailed(String)
}

// MARK: - Service

@MainActor
public enum ImportService {
    // MARK: Localization

    nonisolated static func localized(_ key: String) -> String {
        String(localized: String.LocalizationValue(key))
    }

    nonisolated static func localized(_ key: String, _ arguments: CVarArg...) -> String {
        String(format: localized(key), arguments: arguments)
    }

    // MARK: Encoding

    /// BOM → strict UTF-8 → GB18030 → UTF-16. Returns `nil` when nothing decodes
    /// cleanly, which the UI turns into `import.error.encoding` (§4.3.7).
    public static func detectEncoding(_ data: Data) -> ImportTextEncoding? {
        guard !data.isEmpty else { return nil }

        if data.starts(with: [0xEF, 0xBB, 0xBF]) {
            return String(data: data.dropFirst(3), encoding: .utf8) == nil ? nil : .utf8BOM
        }
        if data.starts(with: [0xFF, 0xFE]) || data.starts(with: [0xFE, 0xFF]) {
            return decodeUTF16(data) == nil ? nil : .utf16
        }
        if String(data: data, encoding: .utf8) != nil { return .utf8 }
        if gb18030Encoding.flatMap({ String(data: data, encoding: $0) }) != nil { return .gb18030 }
        return nil
    }

    /// UTF-16 with or without a BOM. `nil` when the byte stream is not valid UTF-16.
    static func decodeUTF16(_ data: Data) -> String? {
        let encodings: [String.Encoding] = [.utf16, .utf16LittleEndian, .utf16BigEndian]
        for encoding in encodings {
            if let text = String(data: data, encoding: encoding), !text.isEmpty {
                return text
            }
        }
        return nil
    }

    static let gb18030Encoding: String.Encoding? = {
        let cfEncoding = CFStringEncoding(CFStringEncodings.GB_18030_2000.rawValue)
        return String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(cfEncoding))
    }()

    /// Decodes `data`, letting detection pick the encoding unless `encoding` is fixed.
    public static func decode(
        _ data: Data,
        encoding fixed: ImportTextEncoding? = nil
    ) throws -> (encoding: ImportTextEncoding, text: String) {
        guard !data.isEmpty else { throw ImportError.emptyFile }
        guard let encoding = fixed ?? detectEncoding(data) else {
            throw ImportError.encodingUndetectable
        }

        var text: String?

        switch encoding {
        case .utf8BOM:
            text = String(data: data.dropFirst(3), encoding: .utf8)
        case .utf8:
            text = String(data: data, encoding: .utf8)
        case .gb18030:
            text = gb18030Encoding.flatMap { String(data: data, encoding: $0) }
        case .utf16:
            text = decodeUTF16(data)
        }

        guard let text, !text.isEmpty else { throw ImportError.emptyFile }
        return (encoding, text)
    }

    // MARK: Loading

    /// Reads and decodes a file, detecting encoding and (for CSV) the delimiter.
    public static func load(
        _ data: Data,
        fileName: String,
        kind: ImportKind,
        delimiter override: Character? = nil
    ) throws -> ImportSource {
        guard !data.isEmpty else { throw ImportError.emptyFile }
        guard data.count <= maxFileBytes else { throw ImportError.tooLarge }

        let (encoding, text) = try decode(data)
        let delimiter: Character?
        if kind == .csv {
            delimiter = override ?? detectDelimiter(in: text)
        } else {
            delimiter = nil
        }
        return ImportSource(
            kind: kind,
            fileName: fileName,
            fileSize: data.count,
            encoding: encoding,
            text: text,
            delimiter: delimiter
        )
    }

    /// 100 MB guard from §4.3.7.
    public static let maxFileBytes = 100 * 1024 * 1024

    // MARK: Delimiter detection

    /// Counts unquoted `,` `;` and Tab occurrences on the first non-empty lines and
    /// picks the one with the highest total. `nil` when none appears at all.
    public static func detectDelimiter(in text: String) -> Character? {
        let lines = text
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .components(separatedBy: "\n")
            .prefix(200)

        var counts: [Character: Int] = [",": 0, ";": 0, "\t": 0]
        var nonEmptyLines = 0

        for line in lines {
            guard !line.isEmpty else { continue }
            nonEmptyLines += 1
            var inQuotes = false
            for character in line {
                if character == "\"" {
                    inQuotes.toggle()
                } else if !inQuotes, counts[character] != nil {
                    counts[character, default: 0] += 1
                }
            }
        }

        guard nonEmptyLines > 0 else { return nil }
        // A one-line file with a single column has no delimiter to find.
        let best = counts.max { $0.value < $1.value }
        guard let best, best.value > 0 else { return nil }
        return best.key
    }

    // MARK: CSV parsing

    /// RFC 4180 parser: quoted fields, escaped quotes, embedded CR/LF, and a physical
    /// line number per row so errors can point at the right spreadsheet row.
    public static func parseCSV(_ text: String, delimiter: Character) -> CSVTable {
        let scalars = Array(text.unicodeScalars)
        guard let delimiterScalar = delimiter.unicodeScalars.first else {
            return CSVTable(headers: [], rows: [], delimiter: delimiter)
        }

        var parsed: [CSVRow] = []
        var fields: [String] = []
        var field = ""
        var inQuotes = false
        var line = 1
        var recordStart = 1
        var index = 0

        func closeRecord() {
            fields.append(field)
            parsed.append(CSVRow(line: recordStart, fields: fields))
            fields = []
            field = ""
        }

        while index < scalars.count {
            let scalar = scalars[index]

            if inQuotes {
                if scalar == "\"" {
                    if index + 1 < scalars.count, scalars[index + 1] == "\"" {
                        field.append("\"")
                        index += 2
                    } else {
                        inQuotes = false
                        index += 1
                    }
                } else if scalar == "\r" || scalar == "\n" {
                    field.append("\n")
                    if scalar == "\r", index + 1 < scalars.count, scalars[index + 1] == "\n" {
                        index += 1
                    }
                    index += 1
                    line += 1
                } else {
                    field.unicodeScalars.append(scalar)
                    index += 1
                }
                continue
            }

            switch scalar {
            case "\"":
                inQuotes = true
                index += 1
            case delimiterScalar:
                fields.append(field)
                field = ""
                index += 1
            case "\r", "\n":
                closeRecord()
                if scalar == "\r", index + 1 < scalars.count, scalars[index + 1] == "\n" {
                    index += 1
                }
                index += 1
                line += 1
                recordStart = line
            default:
                field.unicodeScalars.append(scalar)
                index += 1
            }
        }

        if !field.isEmpty || !fields.isEmpty {
            closeRecord()
        }

        // A trailing newline produces one empty record, and blank lines in the middle
        // of an Excel export are noise: drop every all-empty row.
        parsed.removeAll { $0.fields.allSatisfy(\.isEmpty) }

        guard let headerRow = parsed.first else {
            return CSVTable(headers: [], rows: [], delimiter: delimiter)
        }
        let headers = headerRow.fields
        let rows = parsed.dropFirst().map { CSVRow(line: $0.line, fields: $0.fields) }
        return CSVTable(headers: headers, rows: Array(rows), delimiter: delimiter)
    }

    // MARK: Header normalization and mapping

    /// Lowercases and drops separators so `Due Date`, `due_date` and `DueDate` match.
    public static func normalizeHeader(_ header: String) -> String {
        header
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US_POSIX"))
            .unicodeScalars
            .filter { CharacterSet.alphanumerics.contains($0) }
            .map(String.init)
            .joined()
    }

    /// Case-insensitive alias mapping; exact canonical headers win over aliases.
    public static func autoMapping(headers: [String]) -> ImportMapping {
        var columns: [ImportField: Int] = [:]

        func assign(_ field: ImportField, _ index: Int) {
            guard columns[field] == nil else { return }
            columns[field] = index
        }

        // Pass 1: canonical headers ("due_date" beats an alias like "date").
        for (index, header) in headers.enumerated() {
            let normalized = normalizeHeader(header)
            for field in ImportField.allCases where normalizeHeader(field.csvHeader) == normalized {
                assign(field, index)
            }
        }

        // Pass 2: aliases.
        for (index, header) in headers.enumerated() {
            let normalized = normalizeHeader(header)
            for field in ImportField.allCases where field.aliases.contains(normalized) {
                assign(field, index)
            }
        }

        return ImportMapping(columns: columns)
    }

    // MARK: Natural key

    /// Minute precision keeps float noise from splitting identical timestamps.
    nonisolated public static func naturalKey(
        title: String,
        dueDate: Date?,
        projectName: String?
    ) -> String {
        var key = title
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
            .split(separator: " ")
            .joined(separator: " ")

        if let dueDate {
            let components = Calendar.current.dateComponents(
                [.year, .month, .day, .hour, .minute],
                from: dueDate
            )
            key += "|\(components.year ?? 0)-\(components.month ?? 0)-\(components.day ?? 0)"
            key += " \(components.hour ?? 0):\(components.minute ?? 0)"
        } else {
            key += "|"
        }

        key += "|" + (projectName?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() ?? "")
        return key
    }

    // MARK: Date parsing

    /// A parsed timestamp plus whether the source was date-only (all-day).
    public struct ParsedDate: Equatable, Sendable {
        public var date: Date
        public var isAllDay: Bool

        public init(date: Date, isAllDay: Bool) {
            self.date = date
            self.isAllDay = isAllDay
        }
    }

    private static var formatterCache: [String: DateFormatter] = [:]

    static func formatter(_ format: String, timeZone: TimeZone = .current) -> DateFormatter {
        let key = "\(format)|\(timeZone.identifier)"
        if let cached = formatterCache[key] { return cached }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = timeZone
        formatter.dateFormat = format
        formatter.isLenient = false
        formatterCache[key] = formatter
        return formatter
    }

    /// Unambiguous formats first, then the order-sensitive ones.
    static let absoluteDateFormats = [
        "yyyy-MM-dd'T'HH:mm:ssZZZZZ",
        "yyyy-MM-dd'T'HH:mm:ss.SSSZZZZZ",
        "yyyy-MM-dd'T'HH:mm:ss'Z'",
        "yyyy-MM-dd'T'HH:mm:ss",
        "yyyy-MM-dd'T'HH:mm",
        "yyyy-MM-dd HH:mm:ss",
        "yyyy-MM-dd HH:mm",
        "yyyyMMdd'T'HHmmss'Z'",
        "yyyyMMdd'T'HHmmss",
    ]

    static func dateFormats(for order: ImportDateOrder) -> [String] {
        let orderSpecific: [String]
        switch order {
        case .monthFirst:
            orderSpecific = [
                "MM/dd/yyyy HH:mm:ss", "MM/dd/yyyy HH:mm", "MM/dd/yyyy",
                "MM.dd.yyyy", "MM-dd-yyyy",
                "dd/MM/yyyy HH:mm:ss", "dd/MM/yyyy HH:mm", "dd/MM/yyyy",
                "dd.MM.yyyy", "dd-MM-yyyy",
            ]
        case .dayFirst:
            orderSpecific = [
                "dd/MM/yyyy HH:mm:ss", "dd/MM/yyyy HH:mm", "dd/MM/yyyy",
                "dd.MM.yyyy", "dd-MM-yyyy",
                "MM/dd/yyyy HH:mm:ss", "MM/dd/yyyy HH:mm", "MM/dd/yyyy",
                "MM.dd.yyyy", "MM-dd-yyyy",
            ]
        }
        return orderSpecific
    }

    /// Parses the formats Veyra exports plus the ones Excel/Numbers emit.
    /// `nil` means "unrecognized" — never silently falls back to today (§4.3.5).
    public static func parseDate(_ raw: String, order: ImportDateOrder = .monthFirst) -> ParsedDate? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        // Date-only fast paths: unambiguous and by far the most common all-day form.
        if trimmed.count == 10 {
            if let date = formatter("yyyy-MM-dd").date(from: trimmed) {
                return ParsedDate(date: date, isAllDay: true)
            }
            if let date = formatter("yyyy/MM/dd").date(from: trimmed) {
                return ParsedDate(date: date, isAllDay: true)
            }
            if let date = formatter("yyyy.MM.dd").date(from: trimmed) {
                return ParsedDate(date: date, isAllDay: true)
            }
        }
        if trimmed.count == 8, trimmed.allSatisfy(\.isNumber),
           let date = formatter("yyyyMMdd").date(from: trimmed) {
            return ParsedDate(date: date, isAllDay: true)
        }

        for format in absoluteDateFormats {
            if let date = formatter(format).date(from: trimmed) {
                return ParsedDate(date: date, isAllDay: false)
            }
        }

        // A trailing zone-less `T` form may still carry a zone-less time.
        for format in dateFormats(for: order) {
            if let date = formatter(format).date(from: trimmed) {
                return ParsedDate(date: date, isAllDay: !trimmed.contains(":"))
            }
        }

        // ISO with an explicit offset but no colon ("+0800").
        if trimmed.count >= 6 {
            let patterns = [
                "yyyy-MM-dd'T'HH:mm:ssZ",
                "yyyy-MM-dd'T'HH:mm:ss.SSSZ",
                "yyyy-MM-dd HH:mm:ssZ",
            ]
            for pattern in patterns {
                if let date = formatter(pattern).date(from: trimmed) {
                    return ParsedDate(date: date, isAllDay: false)
                }
            }
        }
        return nil
    }

    // MARK: Value parsing

    /// `0 none / 1 low / 2 medium / 3 high` plus the words other tools use.
    public static func parsePriority(_ raw: String) -> Int? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !trimmed.isEmpty else { return nil }
        if let value = Int(trimmed) { return (0...3).contains(value) ? value : nil }
        switch trimmed {
        case "none", "no", "无", "无优先级": return 0
        case "low", "低", "低优先级": return 1
        case "medium", "mid", "normal", "中", "中优先级": return 2
        case "high", "高", "高优先级", "urgent", "紧急": return 3
        default: return nil
        }
    }

    /// `normal` / `completed` / `wont_do` / `trashed` plus Chinese labels.
    public static func parseStatus(_ raw: String) -> ImportStatus? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !trimmed.isEmpty else { return nil }
        switch trimmed {
        case "normal", "open", "active", "needs-action", "in-progress", "待办", "正常", "未完成", "进行中":
            return .normal
        case "completed", "complete", "done", "finished", "已完成", "完成", "已办":
            return .completed
        case "wont_do", "wontdo", "won't do", "cancelled", "canceled", "abandoned", "已放弃", "放弃", "不做":
            return .wontDo
        case "trashed", "deleted", "trash", "已删除", "垃圾桶", "回收站":
            return .trashed
        default:
            return nil
        }
    }

    /// Splits a tag cell on `;`, `,`, `|` or newlines, dropping empties and dupes.
    public static func parseTags(_ raw: String) -> [String] {
        var seen = Set<String>()
        var result: [String] = []
        let separators: Set<Character> = [";", ",", "|", "\n"]
        var current = ""
        var pieces: [String] = []
        for character in raw {
            if separators.contains(character) {
                pieces.append(current)
                current = ""
            } else {
                current.append(character)
            }
        }
        pieces.append(current)

        for piece in pieces {
            let trimmed = piece.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            let key = trimmed.lowercased()
            guard seen.insert(key).inserted else { continue }
            result.append(trimmed)
        }
        return result
    }

    /// Parses `[ ] A;[x] B` (the export format) and `- [ ] A` markdown bullets.
    public static func parseChecklist(_ raw: String) -> [ImportChecklistItem] {
        guard !raw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return [] }
        var items: [ImportChecklistItem] = []
        for piece in raw.components(separatedBy: ";") {
            var text = piece.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty else { continue }
            var completed = false
            if text.hasPrefix("[x]") || text.hasPrefix("[X]") {
                completed = true
                text = String(text.dropFirst(3)).trimmingCharacters(in: .whitespaces)
            } else if text.hasPrefix("[ ]") {
                text = String(text.dropFirst(3)).trimmingCharacters(in: .whitespaces)
            } else if text.hasPrefix("- [x]") || text.hasPrefix("- [X]") {
                completed = true
                text = String(text.dropFirst(5)).trimmingCharacters(in: .whitespaces)
            } else if text.hasPrefix("- [ ]") {
                text = String(text.dropFirst(5)).trimmingCharacters(in: .whitespaces)
            } else if text.hasPrefix("- ") {
                text = String(text.dropFirst(2)).trimmingCharacters(in: .whitespaces)
            }
            guard !text.isEmpty else { continue }
            items.append(ImportChecklistItem(title: text, isCompleted: completed))
        }
        return items
    }

    /// `true`/`false`/`1`/`0`/`yes`/`no`/`是`/`否`.
    public static func parseBool(_ raw: String) -> Bool? {
        switch raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "true", "1", "yes", "y", "是": true
        case "false", "0", "no", "n", "否": false
        default: nil
        }
    }
}

// MARK: - iCal model

/// One unfolded content line: `NAME;PARAM=VALUE:value`.
public struct ICalProperty: Sendable, Equatable {
    public var name: String
    public var params: [String: String]
    public var value: String

    public init(name: String, params: [String: String] = [:], value: String) {
        self.name = name
        self.params = params
        self.value = value
    }
}

/// A DTSTART/DTEND/DUE/EXDATE value with its date-only flag and time zone.
public struct ICalDateValue: Sendable, Equatable {
    public var date: Date
    public var isAllDay: Bool
    public var tzid: String?
    public var hadExplicitZone: Bool

    public init(date: Date, isAllDay: Bool, tzid: String? = nil, hadExplicitZone: Bool = false) {
        self.date = date
        self.isAllDay = isAllDay
        self.tzid = tzid
        self.hadExplicitZone = hadExplicitZone
    }
}

/// A VALARM component reduced to the minutes-before-start offset Veyra stores.
public struct ICalAlarm: Sendable, Equatable {
    public var action: String?
    /// Minutes before the event start. `nil` for absolute triggers.
    public var offsetMinutes: Int?

    public init(action: String? = nil, offsetMinutes: Int? = nil) {
        self.action = action
        self.offsetMinutes = offsetMinutes
    }
}

/// One VEVENT / VTODO, before it becomes an `ImportRecord`.
public struct ICalEvent: Identifiable, Sendable, Equatable {
    public var id: Int
    /// 1-based line in the source where `BEGIN:` appeared.
    public var line: Int
    public var component: String
    public var uid: String?
    public var summary: String?
    public var description: String?
    public var dtstart: ICalDateValue?
    public var dtend: ICalDateValue?
    public var due: ICalDateValue?
    public var status: String?
    public var priority: Int?
    public var categories: [String]
    public var rrule: String?
    public var exdates: [ICalDateValue]
    public var alarms: [ICalAlarm]
    public var completed: ICalDateValue?
    public var dtstamp: ICalDateValue?

    public init(
        id: Int,
        line: Int,
        component: String,
        uid: String? = nil,
        summary: String? = nil,
        description: String? = nil,
        dtstart: ICalDateValue? = nil,
        dtend: ICalDateValue? = nil,
        due: ICalDateValue? = nil,
        status: String? = nil,
        priority: Int? = nil,
        categories: [String] = [],
        rrule: String? = nil,
        exdates: [ICalDateValue] = [],
        alarms: [ICalAlarm] = [],
        completed: ICalDateValue? = nil,
        dtstamp: ICalDateValue? = nil
    ) {
        self.id = id
        self.line = line
        self.component = component
        self.uid = uid
        self.summary = summary
        self.description = description
        self.dtstart = dtstart
        self.dtend = dtend
        self.due = due
        self.status = status
        self.priority = priority
        self.categories = categories
        self.rrule = rrule
        self.exdates = exdates
        self.alarms = alarms
        self.completed = completed
        self.dtstamp = dtstamp
    }
}

// MARK: - iCal parsing

extension ImportService {
    /// RFC 5545 unfolding: CRLF/LF followed by a space or tab continues the line.
    static func unfoldLines(_ text: String) -> [(text: String, line: Int)] {
        let raw = text
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .components(separatedBy: "\n")

        var result: [String] = []
        var numbers: [Int] = []
        for (index, line) in raw.enumerated() {
            guard !line.isEmpty else { continue }
            if line.hasPrefix(" ") || line.hasPrefix("\t") {
                if !result.isEmpty {
                    result[result.count - 1].append(String(line.dropFirst()))
                }
            } else {
                result.append(line)
                numbers.append(index + 1)
            }
        }
        return Array(zip(result, numbers))
    }

    /// Splits `NAME;PARAM=VALUE;PARAM2="a,b":value` on the first unquoted colon.
    static func parsePropertyLine(_ line: String) -> ICalProperty? {
        var head = ""
        var value = ""
        var inQuotes = false
        var foundColon = false

        for character in line {
            if foundColon {
                value.append(character)
                continue
            }
            if character == "\"" {
                inQuotes.toggle()
                head.append(character)
                continue
            }
            if character == ":" && !inQuotes {
                foundColon = true
                continue
            }
            head.append(character)
        }
        guard foundColon else { return nil }

        let parts = head.split(separator: ";", omittingEmptySubsequences: false)
        let name = parts.first?.uppercased() ?? ""
        var params: [String: String] = [:]
        for part in parts.dropFirst() {
            guard let equals = part.firstIndex(of: "=") else { continue }
            let key = part[..<equals].uppercased()
            let raw = String(part[part.index(after: equals)...])
            params[key] = raw.replacingOccurrences(of: "\"", with: "")
        }
        return ICalProperty(name: name, params: params, value: value)
    }

    /// Parses every VEVENT and VTODO in the file; malformed lines are skipped.
    public static func parseICal(_ text: String) -> [ICalEvent] {
        var events: [ICalEvent] = []
        var current: ICalEvent?
        var alarm: ICalAlarm?

        func apply(_ property: ICalProperty, to event: inout ICalEvent) {
            switch property.name {
            case "UID":
                event.uid = property.value
            case "SUMMARY":
                event.summary = icalUnescape(property.value)
            case "DESCRIPTION":
                event.description = icalUnescape(property.value)
            case "DTSTART":
                event.dtstart = parseICalDateValue(property)
            case "DTEND":
                event.dtend = parseICalDateValue(property)
            case "DUE":
                event.due = parseICalDateValue(property)
            case "STATUS":
                event.status = property.value.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
            case "PRIORITY":
                event.priority = Int(property.value.trimmingCharacters(in: .whitespaces))
            case "CATEGORIES":
                event.categories = parseCategories(property.value)
            case "RRULE":
                event.rrule = property.value
            case "EXDATE":
                event.exdates.append(contentsOf: parseICalDateList(property))
            case "COMPLETED":
                event.completed = parseICalDateValue(property)
            case "DTSTAMP":
                event.dtstamp = parseICalDateValue(property)
            default:
                break
            }
        }

        for (rawLine, number) in unfoldLines(text) {
            guard let property = parsePropertyLine(rawLine) else { continue }
            switch property.name {
            case "BEGIN":
                switch property.value.trimmingCharacters(in: .whitespaces).uppercased() {
                case "VEVENT", "VTODO":
                    current = ICalEvent(
                        id: events.count + 1,
                        line: number,
                        component: property.value.uppercased()
                    )
                case "VALARM":
                    alarm = ICalAlarm()
                default:
                    break
                }
            case "END":
                switch property.value.trimmingCharacters(in: .whitespaces).uppercased() {
                case "VEVENT", "VTODO":
                    if let current { events.append(current) }
                    current = nil
                case "VALARM":
                    if let alarm { current?.alarms.append(alarm) }
                    alarm = nil
                default:
                    break
                }
            default:
                if var activeAlarm = alarm {
                    switch property.name {
                    case "ACTION": activeAlarm.action = property.value.uppercased()
                    case "TRIGGER": activeAlarm.offsetMinutes = parseAlarmOffset(property)
                    default: break
                    }
                    alarm = activeAlarm
                } else if var activeEvent = current {
                    apply(property, to: &activeEvent)
                    current = activeEvent
                }
            }
        }

        return events
    }

    /// Splits an EXDATE line on unescaped commas, then parses each value.
    static func parseICalDateList(_ property: ICalProperty) -> [ICalDateValue] {
        splitICalList(property.value).compactMap { value in
            parseICalDateValue(
                ICalProperty(name: property.name, params: property.params, value: value)
            )
        }
    }

    /// CATEGORIES uses unescaped commas as separators.
    static func parseCategories(_ value: String) -> [String] {
        var seen = Set<String>()
        var result: [String] = []
        for piece in splitICalList(value) {
            let trimmed = icalUnescape(piece).trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            guard seen.insert(trimmed.lowercased()).inserted else { continue }
            result.append(trimmed)
        }
        return result
    }

    /// Splits a property value on commas that are not preceded by a backslash.
    static func splitICalList(_ value: String) -> [String] {
        var result: [String] = []
        var current = ""
        var escaped = false
        for character in value {
            if escaped {
                current.append(character)
                escaped = false
                continue
            }
            if character == "\\" {
                current.append(character)
                escaped = true
                continue
            }
            if character == "," {
                result.append(current)
                current = ""
            } else {
                current.append(character)
            }
        }
        result.append(current)
        return result
    }

    /// `\n` → newline, `\,` → `,`, `\;` → `;`, `\\` → `\`.
    public static func icalUnescape(_ text: String) -> String {
        var result = ""
        var escaped = false
        for character in text {
            if escaped {
                switch character {
                case "n", "N": result.append("\n")
                case "t", "T": result.append("\t")
                default: result.append(character)
                }
                escaped = false
                continue
            }
            if character == "\\" {
                escaped = true
                continue
            }
            result.append(character)
        }
        if escaped { result.append("\\") }
        return result
    }

    /// `VALUE=DATE` → all-day; `Z` → UTC; `TZID=` → that zone; otherwise local.
    public static func parseICalDateValue(_ property: ICalProperty) -> ICalDateValue? {
        var value = property.value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return nil }

        let isDateParameter = property.params["VALUE"]?.uppercased() == "DATE"
        let isAllDay = isDateParameter || (value.count == 8 && value.allSatisfy(\.isNumber))

        var timeZone = TimeZone.current
        var hadExplicitZone = false
        if !isAllDay, let tzid = property.params["TZID"], let zone = TimeZone(identifier: tzid) {
            timeZone = zone
            hadExplicitZone = true
        }
        if value.hasSuffix("Z") || value.hasSuffix("z") {
            value.removeLast()
            timeZone = TimeZone(secondsFromGMT: 0) ?? .current
            hadExplicitZone = true
        }

        let format = isAllDay ? "yyyyMMdd" : "yyyyMMdd'T'HHmmss"
        guard let date = formatter(format, timeZone: isAllDay ? .current : timeZone).date(from: value) else {
            return nil
        }
        return ICalDateValue(
            date: date,
            isAllDay: isAllDay,
            tzid: property.params["TZID"],
            hadExplicitZone: hadExplicitZone
        )
    }

    /// `-PT15M` → 15 minutes before, `PT15M` → -15 (after the start).
    static func parseAlarmOffset(_ property: ICalProperty) -> Int? {
        // RELATED=END is not expressible; the offset still applies to the due date,
        // which is the closest Veyra equivalent.
        let trigger = property.value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let minutes = parseICalDuration(trigger) else { return nil }
        return -minutes
    }

    /// Parses an RFC 5545 DURATION into minutes. Positive means after the start.
    public static func parseICalDuration(_ raw: String) -> Int? {
        var text = raw.uppercased().trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }

        var sign = 1
        if text.hasPrefix("-") {
            sign = -1
            text.removeFirst()
        } else if text.hasPrefix("+") {
            text.removeFirst()
        }
        guard text.hasPrefix("P") else { return nil }
        text.removeFirst()

        var total = 0
        var digits = ""
        var inTime = false

        for character in text {
            if character.isNumber {
                digits.append(character)
                continue
            }
            // "T" starts the time part and never carries a number of its own.
            if character == "T" {
                guard digits.isEmpty else { return nil }
                inTime = true
                continue
            }
            guard let value = Int(digits) else { return nil }
            switch character {
            case "W":
                total += value * 7 * 24 * 60
            case "D":
                total += value * 24 * 60
            case "H":
                total += value * 60
            case "M" where inTime:
                total += value
            case "S":
                break
            default:
                return nil
            }
            digits = ""
        }
        guard digits.isEmpty else { return nil }
        return sign * total
    }

    // MARK: RRULE

    static let supportedRRuleKeys: Set<String> = [
        "FREQ", "INTERVAL", "BYDAY", "BYMONTHDAY", "BYMONTH", "COUNT", "UNTIL", "WKST",
    ]

    static func weekdayNumber(_ code: String) -> Int? {
        switch code {
        case "SU": 1
        case "MO": 2
        case "TU": 3
        case "WE": 4
        case "TH": 5
        case "FR": 6
        case "SA": 7
        default: nil
        }
    }

    /// Parses the RRULE subset Veyra can express. Anything else returns `nil` plus a
    /// downgrade warning, which the caller turns into a single (non-repeating) task.
    public static func parseRRule(
        _ raw: String,
        anchor: Date? = nil,
        row: Int = 0
    ) -> (rule: RecurrenceRule?, issues: [ImportIssue]) {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return (nil, []) }

        func downgrade() -> (RecurrenceRule?, [ImportIssue]) {
            (
                nil,
                [
                    ImportIssue(
                        row: row,
                        column: "recurrence",
                        code: .unsupportedRecurrence,
                        reason: localized("import.warning.recurrenceDowngraded"),
                        rawValue: trimmed,
                        severity: .warning
                    ),
                ]
            )
        }

        var components: [String: String] = [:]
        for part in trimmed.split(separator: ";") {
            guard let equals = part.firstIndex(of: "=") else { continue }
            components[part[..<equals].uppercased()] = String(part[part.index(after: equals)...])
        }

        if components.keys.contains(where: { !supportedRRuleKeys.contains($0) }) {
            return downgrade()
        }

        guard let frequencyRaw = components["FREQ"]?.uppercased() else { return downgrade() }
        let frequency: RecurrenceFrequency
        switch frequencyRaw {
        case "DAILY": frequency = .daily
        case "WEEKLY": frequency = .weekly
        case "MONTHLY": frequency = .monthly
        case "YEARLY": frequency = .yearly
        default: return downgrade()
        }

        var interval = 1
        if let raw = components["INTERVAL"] {
            guard let value = Int(raw), value >= 1 else { return downgrade() }
            interval = value
        }

        var rule = RecurrenceRule(frequency: frequency, interval: interval)

        if let raw = components["COUNT"] {
            guard let value = Int(raw), value > 0 else { return downgrade() }
            rule.count = value
        }

        if let raw = components["UNTIL"] {
            guard let until = parseICalDateValue(ICalProperty(name: "UNTIL", value: raw))?.date else {
                return downgrade()
            }
            rule.until = until
        }

        if let raw = components["BYDAY"] {
            let parts = raw.split(separator: ",").map { String($0).trimmingCharacters(in: .whitespaces).uppercased() }
            switch frequency {
            case .weekly:
                var weekdays = Set<Int>()
                for part in parts {
                    guard let weekday = weekdayNumber(part) else { return downgrade() }
                    weekdays.insert(weekday)
                }
                rule.weekdays = weekdays
            case .monthly:
                guard parts.count == 1 else { return downgrade() }
                let part = parts[0]
                guard part.count >= 3 else { return downgrade() }
                let code = String(part.suffix(2))
                guard let weekday = weekdayNumber(code) else { return downgrade() }
                let ordinalText = String(part.dropLast(2))
                guard let ordinal = Int(ordinalText), ordinal != 0, (-1...5).contains(ordinal) else {
                    return downgrade()
                }
                rule.monthlyWeekday = weekday
                rule.monthlyWeekdayOrdinal = ordinal
            case .daily, .yearly:
                // BYDAY is not expressible for these frequencies in Veyra.
                return downgrade()
            }
        }

        if let raw = components["BYMONTHDAY"] {
            var monthDays = Set<Int>()
            for part in raw.split(separator: ",") {
                guard let value = Int(part.trimmingCharacters(in: .whitespaces)), value != 0 else {
                    return downgrade()
                }
                monthDays.insert(value)
            }
            guard !monthDays.isEmpty else { return downgrade() }
            rule.monthDays = monthDays
        }

        if let raw = components["BYMONTH"] {
            guard frequency == .yearly, let anchor else { return downgrade() }
            let months = raw.split(separator: ",").compactMap { Int($0.trimmingCharacters(in: .whitespaces)) }
            guard months.count == 1 else { return downgrade() }
            let anchorMonth = Calendar.current.component(.month, from: anchor)
            guard months.first == anchorMonth else { return downgrade() }
        }

        // A yearly rule is anchored to the start month/day; a BYMONTHDAY that
        // disagrees with that anchor cannot be represented.
        if frequency == .yearly, let anchor, !rule.monthDays.isEmpty {
            let anchorDay = Calendar.current.component(.day, from: anchor)
            if rule.monthDays != [anchorDay] { return downgrade() }
        }

        return (rule, [])
    }

    // MARK: - iCal → record

    static func taskID(fromUID uid: String?) -> UUID? {
        guard let uid else { return nil }
        let normalized = uid.lowercased()
        let suffix = "@veyra.local"
        guard normalized.hasSuffix(suffix) else { return nil }
        return UUID(uuidString: String(normalized.dropLast(suffix.count)))
    }

    /// `PRIORITY` 0 = none, 1-4 high, 5 medium, 6-9 low (§4.3.3).
    static func priority(fromICal value: Int?) -> Int {
        guard let value, value > 0 else { return 0 }
        switch value {
        case 1...4: return 3
        case 5: return 2
        default: return 1
        }
    }

    /// Builds a record from one event, collecting downgrade and fallback warnings.
    static func makeRecord(from event: ICalEvent) -> ImportRecord {
        var issues: [ImportIssue] = []
        let row = event.id

        var title = event.summary?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if title.isEmpty {
            title = localized("import.untitled")
            issues.append(
                ImportIssue(
                    row: row,
                    column: "SUMMARY",
                    code: .missingSummary,
                    reason: localized("import.warning.untitled"),
                    severity: .warning
                )
            )
        }

        var status = ImportStatus.normal
        switch event.status {
        case "COMPLETED":
            status = .completed
        case "CANCELLED":
            status = .wontDo
        default:
            break
        }

        // Dates. Export writes DTSTART=startDate and DTEND=dueDate; a one-day
        // all-day DTEND is normalized back to a single all-day due date.
        var dueDate: Date?
        var startDate: Date?
        var isAllDay = false

        if let start = event.dtstart {
            isAllDay = start.isAllDay
            let end = event.dtend ?? event.due
            if let end {
                let isSingleAllDay = start.isAllDay
                    && Calendar.current.dateComponents([.day], from: start.date, to: end.date).day == 1
                    && Calendar.current.component(.hour, from: start.date) == 0
                if isSingleAllDay {
                    dueDate = start.date
                } else {
                    startDate = start.date
                    dueDate = end.date
                }
            } else {
                dueDate = start.date
            }
        } else if let due = event.due {
            dueDate = due.date
            isAllDay = due.isAllDay
        }

        if let start = event.dtstart, start.hadExplicitZone == false, start.isAllDay == false {
            issues.append(
                ImportIssue(
                    row: row,
                    column: "DTSTART",
                    code: .missingTimezone,
                    reason: localized("import.warning.missingTimezone"),
                    severity: .warning
                )
            )
        }

        var completedAt: Date?
        if status == .completed {
            completedAt = event.completed?.date ?? event.dtstamp?.date ?? Date.now
        }

        var recurrence: RecurrenceRule?
        if let rrule = event.rrule {
            let parsed = parseRRule(rrule, anchor: event.dtstart?.date ?? event.due?.date, row: row)
            recurrence = parsed.rule
            issues.append(contentsOf: parsed.issues)
        }

        let reminderOffsets = event.alarms
            .compactMap(\.offsetMinutes)
            .filter { $0 != 0 }
            .sorted()

        let explicitID = taskID(fromUID: event.uid)

        return ImportRecord(
            id: explicitID ?? UUID(),
            hasExplicitID: explicitID != nil,
            row: row,
            title: title,
            notes: event.description ?? "",
            status: status,
            priority: priority(fromICal: event.priority),
            dueDate: dueDate,
            startDate: startDate,
            isAllDay: isAllDay,
            projectName: nil,
            sectionName: nil,
            tags: event.categories,
            checklist: [],
            recurrence: recurrence,
            exdates: event.exdates.map(\.date).sorted(),
            reminderOffsets: reminderOffsets,
            completedAt: completedAt,
            createdAt: event.dtstamp?.date,
            modifiedAt: nil,
            parentID: nil,
            issues: issues
        )
    }
}

// MARK: - CSV → record

extension ImportService {
    static func reasonText(_ code: ImportIssueCode) -> String {
        switch code {
        case .missingTitle: localized("import.error.missingTitle")
        case .missingSummary: localized("import.warning.untitled")
        case .invalidDate: localized("import.error.invalidDate")
        case .invalidPriority: localized("import.error.invalidPriority")
        case .invalidStatus: localized("import.error.invalidStatus")
        case .invalidBool: localized("import.error.invalidBool")
        case .invalidRecurrence, .unsupportedRecurrence:
            localized("import.warning.recurrenceDowngraded")
        case .invalidID: localized("import.error.invalidID")
        case .duplicateID: localized("import.error.duplicateID")
        case .missingParent: localized("import.error.missingParent")
        case .circularReference: localized("import.error.circular")
        case .missingTimezone: localized("import.warning.missingTimezone")
        case .emptyFile: localized("import.error.emptyFile")
        case .noEvents: localized("import.error.noEvents")
        }
    }

    /// Builds one record from a data row, collecting every parse problem as an issue.
    static func makeRecord(
        row: CSVRow,
        headers: [String],
        mapping: ImportMapping,
        dateOrder: ImportDateOrder
    ) -> ImportRecord {
        var issues: [ImportIssue] = []
        let line = row.line

        func raw(_ field: ImportField) -> String? {
            guard let index = mapping[field], index < row.fields.count else { return nil }
            return row.fields[index]
        }

        func trimmed(_ field: ImportField) -> String? {
            guard let value = raw(field) else { return nil }
            let result = value.trimmingCharacters(in: .whitespacesAndNewlines)
            return result.isEmpty ? nil : result
        }

        func columnName(_ field: ImportField) -> String {
            guard let index = mapping[field], index < headers.count else { return field.csvHeader }
            let header = headers[index].trimmingCharacters(in: .whitespacesAndNewlines)
            return header.isEmpty ? field.displayName : header
        }

        func addIssue(
            _ code: ImportIssueCode,
            _ field: ImportField,
            _ value: String,
            severity: ImportIssue.Severity = .error
        ) {
            issues.append(
                ImportIssue(
                    row: line,
                    column: columnName(field),
                    code: code,
                    reason: reasonText(code),
                    rawValue: value,
                    severity: severity
                )
            )
        }

        // Title is the only required field (§4.3.2 step 4).
        let titleRaw = raw(.title) ?? ""
        let title = titleRaw.trimmingCharacters(in: .whitespacesAndNewlines)
        if title.isEmpty {
            addIssue(.missingTitle, .title, titleRaw)
        }

        // Identity: a valid UUID column wins over the natural key.
        var explicitID: UUID?
        if let idText = trimmed(.id) {
            if let id = UUID(uuidString: idText) {
                explicitID = id
            } else {
                addIssue(.invalidID, .id, idText)
            }
        }

        func parseDateField(_ field: ImportField) -> (Date?, Bool) {
            guard let text = trimmed(field) else { return (nil, false) }
            guard let parsed = parseDate(text, order: dateOrder) else {
                addIssue(.invalidDate, field, text)
                return (nil, false)
            }
            return (parsed.date, parsed.isAllDay)
        }

        let (dueDate, dueWasAllDay) = parseDateField(.dueDate)
        let (startDate, _) = parseDateField(.startDate)
        let (completedAt, _) = parseDateField(.completedAt)
        let (createdAt, _) = parseDateField(.createdAt)
        let (modifiedAt, _) = parseDateField(.modifiedAt)

        var isAllDay = dueWasAllDay
        if let allDayText = trimmed(.allDay) {
            if let flag = parseBool(allDayText) {
                isAllDay = flag
            } else {
                addIssue(.invalidBool, .allDay, allDayText)
            }
        }

        var status = ImportStatus.normal
        if let statusText = trimmed(.status) {
            if let parsed = parseStatus(statusText) {
                status = parsed
            } else {
                addIssue(.invalidStatus, .status, statusText)
            }
        }
        if completedAt != nil, status == .normal {
            status = .completed
        }

        var priority = 0
        if let priorityText = trimmed(.priority) {
            if let parsed = parsePriority(priorityText) {
                priority = parsed
            } else {
                addIssue(.invalidPriority, .priority, priorityText)
            }
        }

        let projectName = trimmed(.project)
        let sectionName = trimmed(.section)

        var tags: [String] = []
        if let tagText = raw(.tags) {
            tags = parseTags(tagText)
        }

        var checklist: [ImportChecklistItem] = []
        if let checklistText = raw(.checklist) {
            checklist = parseChecklist(checklistText)
        }

        var recurrence: RecurrenceRule?
        if let rruleText = trimmed(.recurrence) {
            let parsed = parseRRule(rruleText, anchor: dueDate ?? startDate, row: line)
            recurrence = parsed.rule
            issues.append(contentsOf: parsed.issues)
        }

        var parentID: UUID?
        if let parentText = trimmed(.parentID) {
            if let id = UUID(uuidString: parentText) {
                parentID = id
            } else {
                addIssue(.invalidID, .parentID, parentText)
            }
        }

        return ImportRecord(
            id: explicitID ?? UUID(),
            hasExplicitID: explicitID != nil,
            row: line,
            title: title,
            notes: raw(.notes) ?? "",
            status: status,
            priority: priority,
            dueDate: dueDate,
            startDate: startDate,
            isAllDay: isAllDay,
            projectName: projectName,
            sectionName: sectionName,
            tags: tags,
            checklist: checklist,
            recurrence: recurrence,
            exdates: [],
            reminderOffsets: [],
            completedAt: completedAt,
            createdAt: createdAt,
            modifiedAt: modifiedAt,
            parentID: parentID,
            issues: issues
        )
    }

    // MARK: Reference integrity

    /// Rejects self-parents and parent cycles, and reports parents that exist neither
    /// in the file nor in the library (§4.3.5).
    static func applyReferenceChecks(_ records: inout [ImportRecord], existingIDs: Set<UUID>) {
        var indexByID: [UUID: Int] = [:]
        for (index, record) in records.enumerated() {
            indexByID[record.id] = index
        }

        for index in records.indices {
            guard let parentID = records[index].parentID else { continue }
            let selfID = records[index].id
            let row = records[index].row

            func mark(_ code: ImportIssueCode) {
                records[index].issues.append(
                    ImportIssue(
                        row: row,
                        column: "parent_id",
                        code: code,
                        reason: reasonText(code),
                        rawValue: parentID.uuidString,
                        severity: .error
                    )
                )
            }

            if parentID == selfID {
                mark(.circularReference)
                continue
            }

            var visited: Set<UUID> = [selfID]
            var cursor: UUID? = parentID
            var cyclic = false
            var resolved = false
            var iterations = 0

            while let current = cursor, iterations <= records.count {
                iterations += 1
                if current == selfID {
                    cyclic = true
                    break
                }
                guard visited.insert(current).inserted else {
                    cyclic = true
                    break
                }
                if let parentIndex = indexByID[current] {
                    cursor = records[parentIndex].parentID
                    if cursor == nil {
                        resolved = true
                    }
                } else {
                    resolved = existingIDs.contains(current)
                    break
                }
            }

            if cyclic {
                mark(.circularReference)
            } else if !resolved, !existingIDs.contains(parentID) {
                mark(.missingParent)
            }
        }
    }

    // MARK: Library index

    /// The existing key space used for duplicate detection.
    struct LibraryIndex {
        var ids: Set<UUID> = []
        var keyToID: [String: UUID] = [:]
    }

    static func libraryIndex(in container: ModelContainer) -> LibraryIndex {
        let context = ModelContext(container)
        let tasks = (try? context.fetch(FetchDescriptor<TaskItem>())) ?? []
        let projects = (try? context.fetch(FetchDescriptor<ProjectItem>())) ?? []
        let names = Dictionary(projects.map { ($0.id, $0.name) }, uniquingKeysWith: { first, _ in first })

        var index = LibraryIndex()
        for task in tasks where !task.isDeleted {
            index.ids.insert(task.id)
            let key = naturalKey(
                title: task.title,
                dueDate: task.dueDate,
                projectName: task.projectID.flatMap { names[$0] }
            )
            index.keyToID[key] = task.id
        }
        return index
    }

    /// One conflict per record whose key is already taken, including duplicates that
    /// appear twice inside the same file.
    static func conflicts(
        for records: [ImportRecord],
        index: LibraryIndex
    ) -> [ImportConflict] {
        var seenIDs = index.ids
        var keyToID = index.keyToID
        var result: [ImportConflict] = []

        for record in records where !record.hasErrors {
            var existing: UUID?
            if record.hasExplicitID, seenIDs.contains(record.id) {
                existing = record.id
            } else if let id = keyToID[record.naturalKey] {
                existing = id
            }

            if let existing {
                result.append(
                    ImportConflict(recordID: record.id, existingID: existing, key: record.naturalKey)
                )
            } else {
                seenIDs.insert(record.id)
                keyToID[record.naturalKey] = record.id
            }
        }
        return result
    }

    // MARK: Planning

    /// Parses and validates a CSV source. Nothing is written.
    public static func planCSV(
        source: ImportSource,
        mapping explicit: ImportMapping? = nil,
        dateOrder: ImportDateOrder = .monthFirst,
        in container: ModelContainer
    ) throws -> ImportPlan {
        guard let delimiter = source.delimiter else { throw ImportError.delimiterUndetectable }

        let table = parseCSV(source.text, delimiter: delimiter)
        guard !table.headers.isEmpty else { throw ImportError.missingHeader }

        let mapping = explicit ?? autoMapping(headers: table.headers)
        guard mapping.isTitleMapped else { throw ImportError.missingTitleColumn }

        var records = table.rows.map {
            makeRecord(row: $0, headers: table.headers, mapping: mapping, dateOrder: dateOrder)
        }

        let index = libraryIndex(in: container)
        applyReferenceChecks(&records, existingIDs: index.ids)
        let conflicts = conflicts(for: records, index: index)

        return ImportPlan(
            kind: .csv,
            fileName: source.fileName,
            encoding: source.encoding,
            delimiter: delimiter,
            headers: table.headers,
            mapping: mapping,
            dateOrder: dateOrder,
            records: records,
            conflicts: conflicts
        )
    }

    /// Parses a VCALENDAR into records. Nothing is written.
    public static func planICal(source: ImportSource, in container: ModelContainer) throws -> ImportPlan {
        let events = parseICal(source.text)
        guard !events.isEmpty else { throw ImportError.noEvents }

        var records = events.map(makeRecord(from:))
        let index = libraryIndex(in: container)
        applyReferenceChecks(&records, existingIDs: index.ids)
        let conflicts = conflicts(for: records, index: index)
        let downgraded = records.reduce(0) {
            $0 + $1.issues.filter { $0.code == .unsupportedRecurrence }.count
        }

        return ImportPlan(
            kind: .ical,
            fileName: source.fileName,
            encoding: source.encoding,
            records: records,
            conflicts: conflicts,
            downgradedCount: downgraded
        )
    }
}

// MARK: - Write index

/// Everything the write phase needs to resolve names and find existing rows, loaded
/// once so a 10k-row import does not issue per-row fetches.
@MainActor
final class ImportWriteIndex {
    let context: ModelContext
    var tasksByID: [UUID: TaskItem] = [:]
    var keyToID: [String: UUID] = [:]
    var projectsByName: [String: ProjectItem] = [:]
    var sectionsByKey: [String: SectionItem] = [:]
    var tagNames: Set<String> = []
    var checklistByTask: [UUID: [ChecklistItem]] = [:]
    var exceptionsByTask: [UUID: [RepeatException]] = [:]
    var createdProjects: [String] = []
    var createdTags: [String] = []

    init(context: ModelContext) {
        self.context = context
    }

    func load() {
        let tasks = (try? context.fetch(FetchDescriptor<TaskItem>())) ?? []
        let projects = (try? context.fetch(FetchDescriptor<ProjectItem>())) ?? []
        let sections = (try? context.fetch(FetchDescriptor<SectionItem>())) ?? []
        let tags = (try? context.fetch(FetchDescriptor<TagItem>())) ?? []
        let checklist = (try? context.fetch(FetchDescriptor<ChecklistItem>())) ?? []
        let exceptions = (try? context.fetch(FetchDescriptor<RepeatException>())) ?? []

        let names = Dictionary(projects.map { ($0.id, $0.name) }, uniquingKeysWith: { first, _ in first })
        for task in tasks {
            tasksByID[task.id] = task
            let key = ImportService.naturalKey(
                title: task.title,
                dueDate: task.dueDate,
                projectName: task.projectID.flatMap { names[$0] }
            )
            keyToID[key] = task.id
        }
        for project in projects {
            projectsByName[project.name.lowercased()] = project
        }
        for section in sections {
            sectionsByKey[sectionKey(projectID: section.projectID, name: section.name)] = section
        }
        for tag in tags {
            tagNames.insert(tag.name.lowercased())
        }
        for item in checklist {
            checklistByTask[item.taskID, default: []].append(item)
        }
        for exception in exceptions {
            exceptionsByTask[exception.taskID, default: []].append(exception)
        }
    }

    private func sectionKey(projectID: UUID, name: String) -> String {
        "\(projectID.uuidString)|\(name.lowercased())"
    }

    func existingID(for record: ImportRecord) -> UUID? {
        if record.hasExplicitID, let task = tasksByID[record.id] {
            return task.id
        }
        return keyToID[record.naturalKey]
    }

    func register(_ task: TaskItem, record: ImportRecord) {
        tasksByID[task.id] = task
        keyToID[record.naturalKey] = task.id
    }

    /// Reuses a list by name (case-insensitive) or creates it, deduping the name.
    func projectID(named raw: String?) -> UUID? {
        guard let raw else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let key = trimmed.lowercased()
        if let existing = projectsByName[key] { return existing.id }

        let name = ImportService.uniqueName(base: trimmed, existing: Set(projectsByName.keys))
        let project = ProjectItem(name: name)
        context.insert(project)
        projectsByName[key] = project
        createdProjects.append(name)
        return project.id
    }

    func sectionID(named raw: String?, projectID: UUID?) -> UUID? {
        guard let raw, let projectID else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let key = sectionKey(projectID: projectID, name: trimmed)
        if let existing = sectionsByKey[key] { return existing.id }

        let section = SectionItem(name: trimmed, projectID: projectID)
        context.insert(section)
        sectionsByKey[key] = section
        return section.id
    }

    /// Unknown tags are created (§4.3.5).
    func ensureTag(_ raw: String) {
        let key = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !key.isEmpty, !tagNames.contains(key) else { return }
        tagNames.insert(key)
        context.insert(TagItem(name: key))
        createdTags.append(key)
    }

    func replaceChecklist(taskID: UUID, with items: [ImportChecklistItem]) {
        for existing in checklistByTask[taskID] ?? [] {
            context.delete(existing)
        }
        checklistByTask[taskID] = nil

        for (index, item) in items.enumerated() {
            let row = ChecklistItem(
                id: item.id,
                title: item.title,
                isCompleted: item.isCompleted,
                sortOrder: index,
                taskID: taskID
            )
            context.insert(row)
            checklistByTask[taskID, default: []].append(row)
        }
    }

    func replaceExceptions(for task: TaskItem, with dates: [Date]) {
        for existing in exceptionsByTask[task.id] ?? [] where existing.kind == .exdate {
            context.delete(existing)
        }
        exceptionsByTask[task.id] = nil

        guard !dates.isEmpty, let seriesID = task.seriesID else { return }
        for date in dates {
            let row = RepeatException(
                seriesID: seriesID,
                taskID: task.id,
                originalDate: date,
                kind: .exdate
            )
            context.insert(row)
            exceptionsByTask[task.id, default: []].append(row)
        }
    }
}

// MARK: - Execution

extension ImportService {
    /// "Work", "Work (2)", "Work (3)" … for an auto-created list or tag.
    public static func uniqueName(base: String, existing: Set<String>) -> String {
        let trimmed = base.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !existing.contains(trimmed.lowercased()) else {
            var counter = 2
            while true {
                let candidate = "\(trimmed) (\(counter))"
                if !existing.contains(candidate.lowercased()) { return candidate }
                counter += 1
            }
        }
        return trimmed
    }

    /// Copies record fields onto a task. `createdAt` is only applied on create so an
    /// overwrite keeps the local creation date.
    static func apply(
        _ record: ImportRecord,
        to task: TaskItem,
        at now: Date,
        isCreate: Bool
    ) {
        task.title = record.title
        task.notes = record.notes
        task.dueDate = record.dueDate
        task.startDate = record.startDate
        task.isAllDay = record.isAllDay
        task.priority = record.priority
        task.tags = record.tags
        task.recurrenceRule = record.recurrence

        if record.recurrence != nil {
            task.seriesID = task.id
            task.occurrenceIndex = 0
        } else {
            task.seriesID = nil
            task.occurrenceIndex = 0
        }

        task.reminderOffsets = record.reminderOffsets
        task.reminderMinutesBefore = record.reminderOffsets.first

        task.completedAt = nil
        task.wontDoAt = nil
        task.deletedAt = nil
        switch record.status {
        case .completed:
            task.completedAt = record.completedAt ?? now
        case .wontDo:
            task.wontDoAt = now
        case .trashed:
            task.deletedAt = now
        case .normal:
            break
        }

        task.modifiedAt = record.modifiedAt ?? now
        if isCreate {
            task.createdAt = record.createdAt ?? now
        }
    }

    /// Writes a plan in one transaction.
    ///
    /// Atomic by default: any error and nothing is saved (§4.3.5). With
    /// `skipInvalidRows`, invalid records are dropped and the rest still commit
    /// together. A cancelled run rolls the context back, and the pre-import snapshot
    /// written by `BackupService` stays on disk.
    public static func execute(
        _ plan: ImportPlan,
        options: ImportOptions = ImportOptions(),
        in container: ModelContainer,
        progress: (@MainActor (Int, Int) -> Void)? = nil
    ) async throws -> ImportReport {
        let actionable = options.skipInvalidRows ? plan.validRecords : plan.records
        let errorCount = plan.errorCount

        guard options.skipInvalidRows || errorCount == 0 else {
            throw ImportError.validationBlocked(errorCount: errorCount)
        }

        guard !actionable.isEmpty else {
            return ImportReport(
                created: 0,
                updated: 0,
                skipped: 0,
                errors: errorCount,
                warnings: plan.warningCount,
                issues: plan.issues,
                downgraded: plan.downgradedCount
            )
        }

        // Snapshot first: if it cannot be written, nothing is touched (§4.3.2 step 8).
        let snapshotURL: URL
        do {
            snapshotURL = try BackupService.writePreRestoreSnapshot(from: container)
        } catch {
            throw ImportError.snapshotFailed(error.localizedDescription)
        }

        let context = ModelContext(container)
        context.autosaveEnabled = false
        let index = ImportWriteIndex(context: context)
        index.load()

        var conflictTargets: [UUID: UUID] = [:]
        for conflict in plan.conflicts {
            conflictTargets[conflict.recordID] = conflict.existingID
        }

        let now = Date.now
        var created = 0
        var updated = 0
        var skipped = 0
        var processed = 0

        do {
            for record in actionable {
                if Task.isCancelled { throw CancellationError() }

                if options.strategy != .createNew {
                    let target = index.existingID(for: record) ?? conflictTargets[record.id]
                    if let target {
                        switch options.strategy {
                        case .skipDuplicates:
                            skipped += 1
                            continue
                        case .overwrite:
                            if let task = index.tasksByID[target] {
                                apply(record, to: task, at: now, isCreate: false)
                                task.projectID = index.projectID(named: record.projectName)
                                task.sectionID = index.sectionID(
                                    named: record.sectionName,
                                    projectID: task.projectID
                                )
                                for tag in record.tags { index.ensureTag(tag) }
                                index.replaceChecklist(taskID: task.id, with: record.checklist)
                                index.replaceExceptions(for: task, with: record.exdates)
                                index.register(task, record: record)
                                updated += 1
                                processed += 1
                                continue
                            }
                        case .createNew:
                            break
                        }
                    }
                }

                var taskID = record.id
                if index.tasksByID[taskID] != nil {
                    taskID = UUID()
                }

                let task = TaskItem(
                    id: taskID,
                    title: record.title,
                    notes: record.notes,
                    createdAt: record.createdAt ?? now
                )
                context.insert(task)
                apply(record, to: task, at: now, isCreate: true)
                task.projectID = index.projectID(named: record.projectName)
                task.sectionID = index.sectionID(
                    named: record.sectionName,
                    projectID: task.projectID
                )
                for tag in record.tags { index.ensureTag(tag) }
                index.replaceChecklist(taskID: task.id, with: record.checklist)
                index.replaceExceptions(for: task, with: record.exdates)
                index.register(task, record: record)
                created += 1
                processed += 1

                if processed % 200 == 0 {
                    progress?(processed, actionable.count)
                    await Task.yield()
                }
            }

            if Task.isCancelled { throw CancellationError() }
            try context.save()
        } catch {
            context.rollback()
            if error is CancellationError {
                throw ImportError.cancelled
            }
            if let importError = error as? ImportError { throw importError }
            throw ImportError.writeFailed(error.localizedDescription)
        }

        progress?(processed, actionable.count)

        return ImportReport(
            created: created,
            updated: updated,
            skipped: skipped,
            errors: errorCount,
            warnings: plan.warningCount,
            issues: plan.issues,
            createdProjects: index.createdProjects,
            createdTags: index.createdTags,
            snapshotURL: snapshotURL,
            downgraded: plan.downgradedCount
        )
    }

    // MARK: Error report

    /// `行号 / 列 / 原因 / 原始值` as RFC 4180 CSV, ready for Excel (§4.3.5).
    public static func errorReportCSV(_ issues: [ImportIssue]) -> String {
        let header = [
            localized("import.report.column.row"),
            localized("import.report.column.column"),
            localized("import.report.column.reason"),
            localized("import.report.column.rawValue"),
        ].map(ExportService.csvEscape).joined(separator: ",")

        var lines = [header]
        for issue in issues {
            let fields = [
                String(issue.row),
                issue.column ?? "",
                issue.reason,
                issue.rawValue,
            ]
            lines.append(fields.map(ExportService.csvEscape).joined(separator: ","))
        }
        return lines.joined(separator: "\n") + "\n"
    }

    /// Same as `errorReportCSV` with the UTF-8 BOM Excel needs.
    public static func errorReportData(_ issues: [ImportIssue]) -> Data {
        ExportService.utf8BOM + Data(errorReportCSV(issues).utf8)
    }
}

// MARK: - AppModel bridge

extension AppModel {
    /// Imports a plan, then republishes every in-memory collection.
    ///
    /// Like a restore, an import is not an undoable edit: the undo stack is cleared
    /// and the pre-import snapshot is the recovery path.
    @discardableResult
    func importTasks(
        _ plan: ImportPlan,
        options: ImportOptions = ImportOptions(),
        progress: (@MainActor (Int, Int) -> Void)? = nil
    ) async throws -> ImportReport {
        let report = try await ImportService.execute(
            plan,
            options: options,
            in: container,
            progress: progress
        )
        refresh()
        reconcileTaskTagJoins()
        undoStack.clear()
        selectedTaskID = nil
        objectWillChange.send()
        return report
    }
}

// MARK: - Issue display

extension ImportIssue {
    /// "Row 3: unrecognized date" — the circular-reference copy already carries its
    /// own row number, so it is used verbatim.
    public var displayText: String {
        if code == .circularReference {
            return String(format: reason, row)
        }
        return String(
            format: ImportService.localized("import.error.row"),
            row,
            reason
        )
    }
}


// MARK: - Error descriptions

extension ImportError {
    /// User-facing copy for the load/execute failures the sheet can show inline.
    public var errorDescription: String {
        switch self {
        case .emptyFile:
            ImportService.localized("import.error.emptyFile")
        case .tooLarge:
            ImportService.localized("import.error.tooLarge")
        case .encodingUndetectable:
            ImportService.localized("import.error.encoding")
        case .delimiterUndetectable:
            ImportService.localized("import.error.delimiter")
        case .missingHeader:
            ImportService.localized("import.error.header")
        case .missingTitleColumn:
            ImportService.localized("import.error.missingTitleColumn")
        case .noEvents:
            ImportService.localized("import.error.noEvents")
        case .validationBlocked(let count):
            ImportService.localized("import.error.validationBlocked", count)
        case .cancelled:
            ImportService.localized("import.error.cancelled")
        case .snapshotFailed(let message):
            ImportService.localized("import.error.snapshot", message)
        case .writeFailed(let message):
            ImportService.localized("import.error.write", message)
        }
    }
}
