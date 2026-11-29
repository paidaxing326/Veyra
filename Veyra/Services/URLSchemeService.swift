import Foundation

/// A prefilled Quick Add form, produced by a `veyra://add` link.
///
/// The draft only carries what the link asked for; list names are resolved against the
/// store when the form opens, because a link cannot know a project's UUID.
struct QuickAddDraft: Equatable {
    var title: String = ""
    var notes: String = ""
    /// List (project) name from `&list=`. `nil` means Inbox.
    var listName: String?
    var dueDate: Date?
    var isAllDay: Bool = false
    var priority: Int = 0
    var tags: [String] = []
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
    /// `veyra://add?title=…&list=…&due=…` → open Quick Add, prefilled.
    case add(QuickAddDraft)
    /// `veyra://task/<uuid>` → select the task and show its detail.
    case task(UUID)
}

enum VeyraURLSchemeError: Error, Equatable {
    /// The link does not use the `veyra` scheme at all.
    case notVeyra
    /// A `veyra://` link whose host is neither `add` nor `task`.
    case unsupported
    /// `veyra://add` without a usable `title`.
    case missingTitle
    /// `veyra://task/<something>` where `<something>` is not a UUID.
    case invalidTaskID
}

/// Parses and builds `veyra://` links.
///
/// `URLComponents` does the percent-decoding, so a title may contain spaces, `&`, `=`
/// and non-ASCII text without the caller escaping anything by hand.
enum VeyraURLScheme {
    static let scheme = "veyra"
    static let addHost = "add"
    static let taskHost = "task"

    // MARK: Parsing

    static func parse(_ url: URL) -> Result<VeyraURLRoute, VeyraURLSchemeError> {
        guard url.scheme?.lowercased() == scheme else { return .failure(.notVeyra) }
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            return .failure(.unsupported)
        }

        switch components.host?.lowercased() {
        case addHost:
            return parseAdd(components)
        case taskHost:
            return parseTask(components)
        default:
            return .failure(.unsupported)
        }
    }

    private static func parseAdd(_ components: URLComponents) -> Result<VeyraURLRoute, VeyraURLSchemeError> {
        // First occurrence wins, so `?title=a&title=b` cannot silently rewrite a title.
        var query: [String: String] = [:]
        for item in components.queryItems ?? [] where query[item.name] == nil {
            query[item.name] = item.value ?? ""
        }

        let title = (query["title"] ?? query["name"] ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return .failure(.missingTitle) }

        var draft = QuickAddDraft(title: title)
        draft.notes = (query["notes"] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)

        if let list = query["list"]?.trimmingCharacters(in: .whitespacesAndNewlines),
           !list.isEmpty,
           list.lowercased() != "inbox" {
            draft.listName = list
        }

        if let rawDue = query["due"], !rawDue.isEmpty,
           let due = parseDue(rawDue) {
            draft.dueDate = due.date
            draft.isAllDay = due.isAllDay
        }

        if let rawPriority = query["priority"], let value = Int(rawPriority) {
            draft.priority = min(max(value, 0), 3)
        }

        if let rawTags = query["tags"] {
            draft.tags = rawTags
                .split(separator: ",")
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }
        }

        return .success(.add(draft))
    }

    private static func parseTask(_ components: URLComponents) -> Result<VeyraURLRoute, VeyraURLSchemeError> {
        let pathID = components.path
            .split(separator: "/")
            .last
            .map(String.init)?
            .trimmingCharacters(in: .whitespacesAndNewlines)

        let queryID = components.queryItems?
            .first(where: { $0.name == "id" })?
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
        if let list = draft.listName { items.append(URLQueryItem(name: "list", value: list)) }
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
