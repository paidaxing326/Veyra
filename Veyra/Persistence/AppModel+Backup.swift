import Foundation
import SwiftData

// MARK: - Backup bridge

/// Applies a backup to the library and republishes every in-memory collection.
///
/// `AppModel` keeps its main `ModelContext` private, so the restore itself runs on a
/// dedicated context inside `BackupService` (one transaction, one save). Before that
/// transaction starts, the current library is written to a pre-restore safety copy.
/// Once the save lands, this extension refreshes the main context and the
/// module/content stores so the UI reflects the new library immediately.
extension AppModel {
    @discardableResult
    func restoreBackup(
        _ envelope: BackupEnvelope,
        strategy: RestoreConflictStrategy
    ) throws -> RestoreResult {
        // Safety copy first. If it cannot be written, abort before touching the store.
        let snapshotURL = try BackupService.writePreRestoreSnapshot(from: container)

        let result = try BackupService.restore(
            envelope,
            strategy: strategy,
            into: container,
            preRestoreSnapshotURL: snapshotURL
        )

        // A restore is not an undoable edit: it replaces or merges the whole library.
        // Refresh first (which may register one undo entry from the foreign diff), then
        // clear the stack so ⌘Z can never resurrect a pre-restore record.
        refresh()
        reconcileTaskTagJoins()
        undoStack.clear()

        // Module and content data live on their own contexts over the same container.
        moduleStore.reload()
        contentStore.reload()

        selectedTaskID = nil
        objectWillChange.send()
        return result
    }
}
