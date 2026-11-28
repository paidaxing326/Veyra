import Foundation

/// One reversible change.
///
/// `undo` and `redo` are expected to be idempotent at the boundaries: applying the
/// same snapshot twice converges on the same state, which keeps the stack safe when
/// a window re-renders mid-undo.
public struct UndoableChange: @unchecked Sendable {
    /// A short, user-facing description ("Delete task", "Complete 3 tasks").
    public let name: String
    public let undo: @MainActor () -> Void
    public let redo: @MainActor () -> Void
    /// `true` when a following change of the same kind may be folded into this one.
    /// Used for "complete 5 tasks from the batch bar", which must be a single ⌘Z.
    public let isCoalescible: Bool

    public init(
        name: String,
        undo: @escaping @MainActor () -> Void,
        redo: @escaping @MainActor () -> Void,
        isCoalescible: Bool = false
    ) {
        self.name = name
        self.undo = undo
        self.redo = redo
        self.isCoalescible = isCoalescible
    }
}

/// A bounded undo/redo stack (50 steps by default).
///
/// This is deliberately *not* `Foundation.UndoManager`: the system class owns the
/// responder chain and expects `UndoManager.registerUndo` to be driven by AppKit
/// editing sessions. Veyra needs a domain-level stack that survives view churn and
/// can be unit-tested without a window.
@MainActor
public final class UndoStack {
    public let limit: Int

    private(set) var undoEntries: [UndoableChange] = []
    private(set) var redoEntries: [UndoableChange] = []

    public init(limit: Int = 50) {
        self.limit = max(1, limit)
    }

    // MARK: - Introspection

    public var canUndo: Bool { !undoEntries.isEmpty }
    public var canRedo: Bool { !redoEntries.isEmpty }

    public var undoCount: Int { undoEntries.count }
    public var redoCount: Int { redoEntries.count }

    /// Name of the change that `undo()` would revert next.
    public var nextUndoName: String? { undoEntries.last?.name }
    /// Name of the change that `redo()` would re-apply next.
    public var nextRedoName: String? { redoEntries.last?.name }

    /// Names from oldest to newest, for debugging and acceptance tests.
    public var undoNames: [String] { undoEntries.map(\.name) }
    public var redoNames: [String] { redoEntries.map(\.name) }

    // MARK: - Mutation

    /// Pushes a change. Any pending redo branch is discarded, matching every
    /// desktop editor the user already knows.
    ///
    /// - Parameter coalescing: when `true` and the newest entry is itself
    ///   coalescible, the two are folded into one entry instead of pushing a second
    ///   one. Undo runs the newer half first, so the stack unwinds in reverse order.
    public func register(_ change: UndoableChange, coalescing: Bool = false) {
        if coalescing, let previous = undoEntries.last, previous.isCoalescible {
            undoEntries[undoEntries.count - 1] = UndoableChange(
                name: previous.name,
                undo: { @MainActor in
                    change.undo()
                    previous.undo()
                },
                redo: { @MainActor in
                    previous.redo()
                    change.redo()
                },
                isCoalescible: true
            )
            return
        }

        undoEntries.append(change)
        if undoEntries.count > limit {
            undoEntries.removeFirst(undoEntries.count - limit)
        }
        redoEntries.removeAll(keepingCapacity: true)
    }

    @discardableResult
    public func undo() -> Bool {
        guard let change = undoEntries.popLast() else { return false }
        change.undo()
        redoEntries.append(change)
        return true
    }

    @discardableResult
    public func redo() -> Bool {
        guard let change = redoEntries.popLast() else { return false }
        change.redo()
        undoEntries.append(change)
        return true
    }

    public func clear() {
        undoEntries.removeAll()
        redoEntries.removeAll()
    }
}
