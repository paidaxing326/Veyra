import Foundation

/// A prefilled Quick Add form, produced by a `veyra://add` link.
struct QuickAddDraft: Equatable {
    var title: String = ""
    var notes: String = ""
    /// List (project) name from `&project=` / `&list=`. `nil` means Inbox.
    var listName: String?
    var dueDate: Date?
    var isAllDay: Bool = false
    var priority: Int = 0
    var tags: [String] = []
    /// Non-fatal problems the caller should surface after the form opens.
    var warnings: [String] = []
}

/// Holds the draft a `veyra://add` link produced until Quick Add opens.
///
/// Quick Add is presented by the window shell, which cannot take a parameter without
/// touching a frozen file, so the hand-off goes through this one-slot mailbox instead.
@MainActor
enum QuickAddPrefill {
    private static var pendingDraft: QuickAddDraft?

    static var pending: QuickAddDraft? {
        get { pendingDraft }
        set { pendingDraft = newValue }
    }

    static func consume() -> QuickAddDraft? {
        defer { pendingDraft = nil }
        return pendingDraft
    }
}

// MARK: - Routes

/// One `veyra://` route, parsed and validated.
enum VeyraURLRoute: Equatable {
    /// `veyra://add?title=…&project=…&due=…` → open Quick Add, prefilled.
    case add(QuickAddDraft)
    /// `veyra://task/<uuid>` → select the task and show its detail.
    case task(UUID)
}

/// Every way a link can be rejected. A rejected link never creates a task.
enum VeyraURLSchemeError: Error, Equatable {
    case notVeyra
    case unsupported
    case missingTitle
    case invalidTaskID
    case urlTooLong
    case tooManyParameters
    case duplicateParameter(String)
    case invalidCharacters
    case titleTooLong
    case notesTooLong
    case listTooLong
    case tooManyTags
    case invalidDue
    case invalidAllDay
    case invalidPriority
}

/// Parses and builds `veyra://` links (§4.3C).
///
/// `URLComponents` does the percent-decoding, so a title may contain spaces, `&`, `=`
/// and non-ASCII text without the caller escaping anything by hand. Anything the spec
/// calls invalid — a duplicate parameter, an unknown date, a control character — is
/// rejected instead of silently dropped, so a link can never create half a task.
enum VeyraURLScheme {
    static let scheme = "veyra"
    static let addHost = "add"
    static let taskHost = "task"

    /// §4.3C.6 limits.
    static let maximumURLLength = 8 * 1024
    static let maximumParameters = 20
    static let maximumTitleLength = 500
    static let maximumNotesLength = 4_000
    static let maximumListNameLength = 200
    static let maximumTags = 10

    /// Parameter aliases that mean the same thing.
    static let aliases: [String: String] = [
        "list": "project",
        "name": "title"
    ]

    // MARK: Parsing

    static func parse(_ url: URL) -> Result<VeyraURLRoute, VeyraURLSchemeError> {
        guard url.scheme?.lowercased() == scheme else { return .failure(.notVeyra) }
        guard url.absoluteString.utf8.count <= maximumURLLength else {
            return .failure(.urlTooLong)
        }
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            return .failure(.unsupported)
        }

        switch components.host?.lowercased() {
        case addHost:
            // `veyra://add/foo` is not a route this app knows; §4.3C.6 says unknown
            // paths are rejected instead of silently treated as a bare add.
            let path = components.path
            guard path.isEmpty || path == "/" else { return .failure(.unsupported) }
            return parseAdd(components)
        case taskHost:
            return parseTask(components)
        default:
            return .failure(.unsupported)
        }
    }

    private static func parseAdd(_ components: URLComponents) -> Result<VeyraURLRoute, VeyraURLSchemeError> {
        let query: [(name: String, value: String)]
        do {
            query = try validatedQuery(components)
        } catch let error as VeyraURLSchemeError {
            return .failure(error)
        } catch {
            return .failure(.unsupported)
        }

        var draft = QuickAddDraft()
        var listName: String?
        var allDay: Bool?
        var dueIsDateOnly = false

        for (name, value) in query {
            switch name {
            case "title", "name":
                let title = value.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !title.isEmpty else { return .failure(.missingTitle) }
                guard title.count <= maximumTitleLength else { return .failure(.titleTooLong) }
                draft.title = title

            case "notes":
                guard value.count <= maximumNotesLength else { return .failure(.notesTooLong) }
                draft.notes = value.trimmingCharacters(in: .whitespacesAndNewlines)

            case "project", "list":
                let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
                guard trimmed.count <= maximumListNameLength else { return .failure(.listTooLong) }
                if trimmed.isEmpty || trimmed.lowercased() == "inbox" {
                    listName = nil
                } else {
                    listName = trimmed
                }

            case "due":
                guard let due = parseDue(value) else { return .failure(.invalidDue) }
                draft.dueDate = due.date
                dueIsDateOnly = due.isAllDay

            case "allday":
                let lowered = value.trimmingCharacters(in: .whitespaces).lowercased()
                switch lowered {
                case "true", "1", "yes":
                    allDay = true
                case "false", "0", "no":
                    allDay = false
                default:
                    return .failure(.invalidAllDay)
                }

            case "priority":
                guard let priority = parsePriority(value) else { return .failure(.invalidPriority) }
                draft.priority = priority

            case "tags":
                let tags = value
                    .split(separator: ",")
                    .map { $0.trimmingCharacters(in: .whitespaces) }
                    .filter { !$0.isEmpty }
                guard tags.count <= maximumTags else { return .failure(.tooManyTags) }
                draft.tags = tags

            default:
                // Unknown parameters are ignored: they are how a newer caller stays
                // compatible with an older build.
                continue
            }
        }

        guard !draft.title.isEmpty else { return .failure(.missingTitle) }
        draft.listName = listName
        // An explicit allDay wins; otherwise a date-only due date implies all-day.
        draft.isAllDay = allDay ?? (draft.dueDate == nil ? false : dueIsDateOnly)

        return .success(.add(draft))
    }

    private static func parseTask(_ components: URLComponents) -> Result<VeyraURLRoute, VeyraURLSchemeError> {
        let pathID = components.path
            .split(separator: "/")
            .last
            .map(String.init)?
            .trimmingCharacters(in: .whitespacesAndNewlines)

        let queryID = components.queryItems?
            .first(where: { $0.name.lowercased() == "id" })?
            .value?
            .trimmingCharacters(in: .whitespacesAndNewlines)

        // `veyra://task/<uuid>` puts the identifier in the path; `?id=` is accepted as
        // a fallback for links built by hand.
        let candidate = (pathID?.isEmpty == false) ? pathID : queryID
        guard let raw = candidate, let id = UUID(uuidString: raw) else {
            return .failure(.invalidTaskID)
        }

        return .success(.task(id))
    }

    /// Validates the query as a whole before any field is read: length, parameter count,
    /// duplicates and control characters are all rejection reasons.
    private static func validatedQuery(
        _ components: URLComponents
    ) throws -> [(name: String, value: String)] {
        let items = components.queryItems ?? []
        guard items.count <= maximumParameters else { throw VeyraURLSchemeError.tooManyParameters }

        var seen = Set<String>()
        var result: [(String, String)] = []

        for item in items {
            // Parameter names are case-insensitive on purpose: `Project`, `project` and
            // `LIST` all mean the same thing, and a link built by hand should work.
            let name = item.name.trimmingCharacters(in: .whitespaces).lowercased()
            guard !name.isEmpty else { continue }
            // Aliases share one slot: `project` + `list` or `title` + `name` is a
            // duplicate, not a last-one-wins override.
            let canonical = Self.aliases[name] ?? name
            guard seen.insert(canonical).inserted else {
                throw VeyraURLSchemeError.duplicateParameter(name)
            }

            let value = item.value ?? ""
            guard !containsControlCharacters(value) else {
                throw VeyraURLSchemeError.invalidCharacters
            }

            result.append((name, value))
        }

        return result
    }

    /// NUL and other C0 controls are rejected; newlines, tabs and returns are allowed
    /// because `notes` keeps its line breaks.
    private static func containsControlCharacters(_ value: String) -> Bool {
        value.unicodeScalars.contains { scalar in
            scalar.value == 0 || (scalar.value < 0x20 && scalar != "\n" && scalar != "\r" && scalar != "\t")
        }
    }

    /// `today`, `tomorrow`, `yyyy-MM-dd` (all-day) or ISO-8601 with a time.
    static func parseDue(
        _ raw: String,
        now: Date = .now,
        calendar: Calendar = .current
    ) -> (date: Date, isAllDay: Bool)? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        switch trimmed.lowercased() {
        case "today", "tomorrow":
            let start = calendar.startOfDay(for: now)
            let day = trimmed.lowercased() == "today"
                ? start
                : (calendar.date(byAdding: .day, value: 1, to: start) ?? start)
            let date = calendar.date(bySettingHour: 9, minute: 0, second: 0, of: day) ?? day
            return (date, false)
        default:
            break
        }

        let iso8601 = ISO8601DateFormatter()
        iso8601.formatOptions = [.withInternetDateTime]
        if let date = iso8601.date(from: trimmed) {
            return (date, false)
        }

        let dateOnly = DateFormatter()
        dateOnly.locale = Locale(identifier: "en_US_POSIX")
        dateOnly.calendar = calendar
        dateOnly.timeZone = calendar.timeZone
        dateOnly.dateFormat = "yyyy-MM-dd"
        if let date = dateOnly.date(from: trimmed) {
            return (calendar.startOfDay(for: date), true)
        }

        return nil
    }

    /// `0…3`, or the word form (`none` / `low` / `medium` / `high`).
    static func parsePriority(_ raw: String) -> Int? {
        let trimmed = raw.trimmingCharacters(in: .whitespaces).lowercased()
        switch trimmed {
        case "none", "0": return 0
        case "low", "1": return 1
        case "medium", "2": return 2
        case "high", "3": return 3
        default: return nil
        }
    }

    // MARK: Building

    static func taskURL(for id: UUID) -> URL {
        var components = URLComponents()
        components.scheme = scheme
        components.host = taskHost
        components.path = "/\(id.uuidString)"
        // `URLComponents.url` is only nil when a component is malformed, which a UUID
        // and two fixed strings can never be.
        return components.url ?? URL(string: "\(scheme)://\(taskHost)/\(id.uuidString)")!
    }

    static func addURL(for draft: QuickAddDraft) -> URL? {
        var components = URLComponents()
        components.scheme = scheme
        components.host = addHost

        var items = [URLQueryItem(name: "title", value: draft.title)]
        if let list = draft.listName { items.append(URLQueryItem(name: "project", value: list)) }
        if let due = draft.dueDate {
            items.append(URLQueryItem(name: "due", value: dueParameter(due, isAllDay: draft.isAllDay)))
        }
        if !draft.notes.isEmpty { items.append(URLQueryItem(name: "notes", value: draft.notes)) }
        if draft.priority > 0 { items.append(URLQueryItem(name: "priority", value: String(draft.priority))) }
        if !draft.tags.isEmpty { items.append(URLQueryItem(name: "tags", value: draft.tags.joined(separator: ","))) }
        components.queryItems = items

        return components.url
    }

    private static func dueParameter(_ date: Date, isAllDay: Bool) -> String {
        if isAllDay {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.dateFormat = "yyyy-MM-dd"
            return formatter.string(from: date)
        }
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.string(from: date)
    }
}
