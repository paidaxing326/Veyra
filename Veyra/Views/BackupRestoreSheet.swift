import SwiftUI
import AppKit
import UniformTypeIdentifiers

/// Backup writer and restore flow. Both live here because they share the same
/// summary styling and file-picker behaviour.
struct BackupRestoreSheet: View {
    enum Mode {
        case backup
        case restore
    }

    let mode: Mode

    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss

    // Backup
    @State private var backupRecordCount: Int?
    @State private var savedBackupURL: URL?

    // Restore
    @State private var envelope: BackupEnvelope?
    @State private var dryRun: BackupDryRun?
    @State private var strategy: RestoreConflictStrategy = .merge
    @State private var selectedFileName: String?
    @State private var restoreResult: RestoreResult?

    @State private var errorMessage: String?

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(mode == .backup ? LocalizedStringKey("backup.title.backup") : LocalizedStringKey("backup.title.restore"))
                        .font(.system(size: 20, weight: .semibold))
                    Text(mode == .backup ? LocalizedStringKey("backup.description") : LocalizedStringKey("backup.restore.description"))
                        .font(.callout)
                        .foregroundStyle(.secondary)

                    if mode == .backup {
                        backupContent
                    } else {
                        restoreContent
                    }

                    if let errorMessage {
                        Label(errorMessage, systemImage: "exclamationmark.triangle")
                            .font(.callout)
                            .foregroundStyle(.red)
                    }
                }
                .padding(20)
            }

            Divider()

            HStack {
                Button("action.cancel") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Spacer()
                if mode == .backup {
                    Button("backup.chooseLocation") { chooseBackupLocation() }
                        .buttonStyle(.borderedProminent)
                } else {
                    Button("backup.confirm") { restore() }
                        .buttonStyle(.borderedProminent)
                        .disabled(envelope == nil || restoreResult != nil)
                }
            }
            .padding(16)
        }
        .frame(width: 640, height: 560)
        .onAppear {
            if mode == .backup {
                backupRecordCount = (try? BackupService.makeBackupData(from: model.container).recordCount)
            }
        }
    }

    // MARK: Backup

    private var backupContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let backupRecordCount {
                Label(
                    String(format: String(localized: "backup.recordCount"), backupRecordCount),
                    systemImage: "tray.full"
                )
                .font(.callout)
            }

            Text("backup.contents")
                .font(.callout)
                .foregroundStyle(.secondary)

            if let savedBackupURL {
                HStack(spacing: 10) {
                    Label(
                        String(
                            format: String(localized: "backup.success"),
                            savedBackupURL.lastPathComponent
                        ),
                        systemImage: "checkmark.circle.fill"
                    )
                    .font(.callout)
                    .foregroundStyle(.green)
                    Spacer()
                    Button("export.reveal") {
                        NSWorkspace.shared.activateFileViewerSelecting([savedBackupURL])
                    }
                }
                .padding(10)
                .background(VeyraTheme.accentSoft)
                .clipShape(RoundedRectangle(cornerRadius: VeyraRadius.control))
            }
        }
    }

    private func chooseBackupLocation() {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = BackupService.suggestedFileName()
        panel.allowedContentTypes = [BackupService.backupUTType]
        panel.allowsOtherFileTypes = true
        panel.canCreateDirectories = true

        guard panel.runModal() == .OK, let url = panel.url else { return }

        do {
            let data = try BackupService.makeBackup(from: model.container)
            try data.write(to: url, options: .atomic)
            savedBackupURL = url
            errorMessage = nil
        } catch {
            errorMessage = String(
                format: String(localized: "backup.error.backupFailed"),
                error.localizedDescription
            )
        }
    }

    // MARK: Restore

    private var restoreContent: some View {
        VStack(alignment: .leading, spacing: 14) {
            Button("backup.chooseFile") { chooseBackupFile() }

            if let selectedFileName {
                Text(String(format: String(localized: "backup.selectedFile"), selectedFileName))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if let dryRun {
                VStack(alignment: .leading, spacing: 8) {
                    Text("backup.dryRun.title")
                        .font(.system(size: 13, weight: .semibold))

                    LabeledContent("backup.dryRun.total") {
                        Text("\(dryRun.totalRecords)").monospacedDigit()
                    }
                    LabeledContent("backup.dryRun.new") {
                        Text("\(dryRun.newRecords)").monospacedDigit()
                    }
                    LabeledContent("backup.dryRun.skipped") {
                        Text("\(dryRun.skippedRecords)").monospacedDigit()
                    }
                    LabeledContent("backup.dryRun.conflicts") {
                        Text("\(dryRun.conflictingRecords)").monospacedDigit()
                    }

                    Text(entityCountsSummary(dryRun.entityCounts))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(12)
                .background(VeyraTheme.cardBackground)
                .clipShape(RoundedRectangle(cornerRadius: VeyraRadius.control))
                .overlay(
                    RoundedRectangle(cornerRadius: VeyraRadius.control)
                        .strokeBorder(VeyraTheme.separator)
                )

                VStack(alignment: .leading, spacing: 6) {
                    Text("backup.strategy")
                        .font(.system(size: 13, weight: .semibold))
                    Picker("backup.strategy", selection: $strategy) {
                        ForEach(RestoreConflictStrategy.allCases) { strategy in
                            Text(strategyTitle(strategy)).tag(strategy)
                        }
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: strategy) { _, _ in recomputeDryRun() }

                    Text(strategyDetail(strategy))
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    if strategy == .replaceAll {
                        Label(
                            String(
                                format: String(localized: "backup.dryRun.replaceWarning"),
                                dryRun.localRecords
                            ),
                            systemImage: "exclamationmark.triangle"
                        )
                        .font(.caption)
                        .foregroundStyle(.orange)
                    }
                }
            }

            if let restoreResult {
                VStack(alignment: .leading, spacing: 6) {
                    Label(
                        String(
                            format: String(localized: "backup.restoreSuccess"),
                            restoreResult.importedRecords
                        ),
                        systemImage: "checkmark.circle.fill"
                    )
                    .font(.callout)
                    .foregroundStyle(.green)

                    if let snapshotURL = restoreResult.preRestoreSnapshotURL {
                        Text(
                            String(
                                format: String(localized: "backup.restoreSnapshotSaved"),
                                snapshotURL.lastPathComponent
                            )
                        )
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(10)
                .background(VeyraTheme.accentSoft)
                .clipShape(RoundedRectangle(cornerRadius: VeyraRadius.control))
            }
        }
    }

    private func chooseBackupFile() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [BackupService.backupUTType]
        panel.allowsOtherFileTypes = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false

        guard panel.runModal() == .OK, let url = panel.url else { return }

        do {
            let data = try Data(contentsOf: url)
            let decoded = try BackupService.decodeBackup(from: data)
            envelope = decoded
            selectedFileName = url.lastPathComponent
            restoreResult = nil
            errorMessage = nil
            dryRun = try BackupService.dryRun(
                decoded,
                into: model.container,
                strategy: strategy
            )
        } catch {
            envelope = nil
            dryRun = nil
            selectedFileName = url.lastPathComponent
            restoreResult = nil
            errorMessage = error.localizedDescription
        }
    }

    private func recomputeDryRun() {
        guard let envelope else { return }
        do {
            dryRun = try BackupService.dryRun(
                envelope,
                into: model.container,
                strategy: strategy
            )
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func restore() {
        guard let envelope else { return }
        do {
            restoreResult = try model.restoreBackup(envelope, strategy: strategy)
            self.envelope = nil
            dryRun = nil
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func entityCountsSummary(_ counts: BackupCounts) -> String {
        let items: [(String, Int)] = [
            (String(localized: "backup.entity.tasks"), counts.tasks),
            (String(localized: "backup.entity.projects"), counts.projects),
            (String(localized: "backup.entity.groups"), counts.groups),
            (String(localized: "backup.entity.sections"), counts.sections),
            (String(localized: "backup.entity.tags"), counts.tags),
            (String(localized: "backup.entity.checklistItems"), counts.checklistItems),
            (String(localized: "backup.entity.filters"), counts.filters),
            (String(localized: "backup.entity.notes"), counts.notes),
            (String(localized: "backup.entity.templates"), counts.templates),
            (String(localized: "backup.entity.habits"), counts.habits),
            (String(localized: "backup.entity.habitCheckins"), counts.habitCheckins),
            (String(localized: "backup.entity.focusSessions"), counts.focusSessions),
            (String(localized: "backup.entity.countdowns"), counts.countdowns),
            (String(localized: "backup.entity.attachments"), counts.attachments),
            (String(localized: "backup.entity.repeatExceptions"), counts.repeatExceptions),
            (String(localized: "backup.entity.stickies"), counts.stickies),
            (String(localized: "backup.entity.matrixProfiles"), counts.matrixProfiles),
            (String(localized: "backup.entity.matrixQuadrants"), counts.matrixQuadrants),
            (String(localized: "backup.entity.activities"), counts.activities)
        ]
        return items.filter { $0.1 > 0 }.map { "\($0.0) \($0.1)" }.joined(separator: " · ")
    }

    private func strategyTitle(_ strategy: RestoreConflictStrategy) -> String {
        switch strategy {
        case .replaceAll: String(localized: "backup.strategy.replaceAll")
        case .merge: String(localized: "backup.strategy.merge")
        case .skipDuplicates: String(localized: "backup.strategy.skipDuplicates")
        }
    }

    private func strategyDetail(_ strategy: RestoreConflictStrategy) -> String {
        switch strategy {
        case .replaceAll: String(localized: "backup.strategy.replaceAll.detail")
        case .merge: String(localized: "backup.strategy.merge.detail")
        case .skipDuplicates: String(localized: "backup.strategy.skipDuplicates.detail")
        }
    }
}
