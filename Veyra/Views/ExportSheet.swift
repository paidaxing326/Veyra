import SwiftUI
import AppKit

/// Format, scope and option pickers, live 20-line preview, progress/cancel and
/// Finder reveal for task exports.
struct ExportSheet: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss

    private enum ScopeOption: String, CaseIterable, Identifiable {
        case all
        case currentList
        case currentFilter
        case currentTask

        var id: String { rawValue }
    }

    @State private var format: ExportFormat = .markdown
    @State private var scopeOption: ScopeOption = .all
    @State private var options = ExportOptions()
    @State private var previewText = ""
    @State private var snapshot: ExportSnapshot?
    @State private var exportedURL: URL?
    @State private var errorMessage: String?
    @State private var isExporting = false
    @State private var progress: Double = 0
    @State private var exportTask: Task<Void, Never>?

    private var scope: ExportScope {
        switch scopeOption {
        case .all:
            return .all
        case .currentList:
            if case .project(let id) = model.selection { return .project(id) }
            return .all
        case .currentFilter:
            if case .filter(let id) = model.selection { return .filter(id) }
            return .all
        case .currentTask:
            if let id = model.selectedTaskID { return .task(id) }
            return .all
        }
    }

    private var hasCurrentList: Bool {
        if case .project = model.selection { return true }
        return false
    }

    private var hasCurrentFilter: Bool {
        if case .filter = model.selection { return true }
        return false
    }

    private var hasCurrentTask: Bool { model.selectedTaskID != nil }

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .top, spacing: 16) {
                leftPane
                previewPane
            }
            .padding(20)

            Divider()

            HStack(spacing: 12) {
                if isExporting {
                    ProgressView(value: progress)
                        .frame(maxWidth: 220)
                        .accessibilityLabel(Text("export.progress"))
                    Button("action.cancel") { cancelExport() }
                        .disabled(exportTask == nil)
                }
                Spacer()
                Button("action.cancel") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                    .disabled(isExporting)
                Button("export.button") { export() }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
                    .disabled((snapshot?.tasks.isEmpty ?? true) || isExporting)
            }
            .padding(16)
        }
        .frame(width: 760, height: 540)
        .onAppear {
            if hasCurrentTask {
                scopeOption = .currentTask
            } else if hasCurrentFilter {
                scopeOption = .currentFilter
            } else if hasCurrentList {
                scopeOption = .currentList
            }
            regeneratePreview()
        }
        .onChange(of: format) { _, _ in regeneratePreview() }
        .onChange(of: scopeOption) { _, _ in regeneratePreview() }
        .onChange(of: options) { _, _ in regeneratePreview() }
    }

    // MARK: Left pane

    private var leftPane: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text("export.title")
                    .font(.system(size: 18, weight: .semibold))
                Text("export.subtitle")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("export.format")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Picker("export.format", selection: $format) {
                    ForEach(ExportFormat.allCases) { format in
                        Text(formatTitle(format)).tag(format)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("export.scope")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Picker("export.scope", selection: $scopeOption) {
                    Text("export.scope.all").tag(ScopeOption.all)
                    Text("export.scope.list")
                        .tag(ScopeOption.currentList)
                        .disabled(!hasCurrentList)
                    Text("export.scope.filter")
                        .tag(ScopeOption.currentFilter)
                        .disabled(!hasCurrentFilter)
                    Text("export.scope.task")
                        .tag(ScopeOption.currentTask)
                        .disabled(!hasCurrentTask)
                }
                .labelsHidden()
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("export.options")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Toggle("export.includeCompleted", isOn: $options.includeCompleted)
                Toggle("export.includeWontDo", isOn: $options.includeWontDo)
                Toggle("export.includeNotes", isOn: $options.includeNotes)
                Toggle("export.includeChecklist", isOn: $options.includeChecklist)
                Toggle("export.includeNoDate", isOn: $options.includeNoDate)
            }

            if let snapshot, snapshot.recurrenceWarnings > 0 {
                Label(
                    String(
                        format: String(localized: "export.warning.downgraded"),
                        snapshot.recurrenceWarnings
                    ),
                    systemImage: "exclamationmark.triangle"
                )
                .font(.caption)
                .foregroundStyle(.orange)
            }

            if let errorMessage {
                Label(errorMessage, systemImage: "exclamationmark.triangle")
                    .font(.caption)
                    .foregroundStyle(.red)
            }
        }
        .frame(width: 260, alignment: .leading)
    }

    // MARK: Preview

    private var previewPane: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("export.preview")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                if let snapshot, !snapshot.tasks.isEmpty {
                    Text("\(snapshot.tasks.count)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }

            if format == .csv {
                CSVPreviewView(text: previewText)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(VeyraTheme.cardBackground)
                    .clipShape(RoundedRectangle(cornerRadius: VeyraRadius.control))
                    .overlay(
                        RoundedRectangle(cornerRadius: VeyraRadius.control)
                            .strokeBorder(VeyraTheme.separator)
                    )
            } else {
                ScrollView {
                    Text(previewText.isEmpty ? String(localized: "export.empty") : previewText)
                        .font(.system(.callout, design: .monospaced))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                        .textSelection(.enabled)
                }
                .background(VeyraTheme.cardBackground)
                .clipShape(RoundedRectangle(cornerRadius: VeyraRadius.control))
                .overlay(
                    RoundedRectangle(cornerRadius: VeyraRadius.control)
                        .strokeBorder(VeyraTheme.separator)
                )
            }

            if let exportedURL {
                HStack(spacing: 10) {
                    if FileManager.default.fileExists(atPath: exportedURL.path) {
                        Label(
                            String(
                                format: String(localized: "export.success"),
                                exportedURL.lastPathComponent
                            ),
                            systemImage: "checkmark.circle.fill"
                        )
                        .font(.callout)
                        .foregroundStyle(.green)
                        Spacer()
                        Button("export.reveal") {
                            NSWorkspace.shared.activateFileViewerSelecting([exportedURL])
                        }
                        .accessibilityLabel(Text("export.reveal"))
                    } else {
                        Label("export.fileMissing", systemImage: "exclamationmark.triangle")
                            .font(.callout)
                            .foregroundStyle(.orange)
                        Spacer()
                        Button("export.reveal") {}
                            .disabled(true)
                    }
                }
                .padding(10)
                .background(VeyraTheme.accentSoft)
                .clipShape(RoundedRectangle(cornerRadius: VeyraRadius.control))
            }
        }
    }

    // MARK: Actions

    private func regeneratePreview() {
        let next = ExportService.snapshot(from: model, scope: scope, options: options)
        snapshot = next
        previewText = ExportService.preview(
            ExportService.render(next, format: format),
            lineLimit: 20
        )
        exportedURL = nil
        errorMessage = nil
    }

    private func export() {
        guard let snapshot else { return }
        let panel = NSSavePanel()
        panel.nameFieldStringValue = ExportService.suggestedFileName(for: format)
        panel.allowedContentTypes = [format.utType]
        panel.canCreateDirectories = true

        guard panel.runModal() == .OK, let url = panel.url else { return }

        isExporting = true
        progress = 0
        errorMessage = nil
        exportedURL = nil

        exportTask = Task { @MainActor in
            do {
                progress = 0.2
                await Task.yield()
                try Task.checkCancellation()
                let data = ExportService.data(snapshot, format: format)
                progress = 0.7
                await Task.yield()
                try Task.checkCancellation()
                try data.write(to: url, options: .atomic)
                progress = 1
                exportedURL = url
                isExporting = false
            } catch is CancellationError {
                try? FileManager.default.removeItem(at: url)
                isExporting = false
            } catch {
                errorMessage = String(
                    format: String(localized: "export.error.write"),
                    error.localizedDescription
                )
                isExporting = false
            }
        }
    }

    private func cancelExport() {
        exportTask?.cancel()
        isExporting = false
    }

    private func formatTitle(_ format: ExportFormat) -> String {
        switch format {
        case .markdown: String(localized: "export.format.markdown")
        case .csv: String(localized: "export.format.csv")
        case .ical: String(localized: "export.format.ical")
        case .txt: String(localized: "export.format.txt")
        }
    }
}

/// A small table for the CSV preview (header + first 20 rows).
private struct CSVPreviewView: View {
    let text: String

    private var rows: [[String]] {
        ExportService.parseCSV(text, limit: 20)
    }

    var body: some View {
        ScrollView([.horizontal, .vertical]) {
            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 4) {
                if let header = rows.first {
                    GridRow {
                        ForEach(Array(header.enumerated()), id: \.offset) { _, cell in
                            Text(cell)
                                .font(.caption.bold())
                                .lineLimit(1)
                        }
                    }
                }
                ForEach(Array(rows.dropFirst().enumerated()), id: \.offset) { _, row in
                    GridRow {
                        ForEach(Array(row.enumerated()), id: \.offset) { _, cell in
                            Text(cell)
                                .font(.caption.monospaced())
                                .lineLimit(1)
                        }
                    }
                }
            }
            .padding(10)
        }
    }
}
