import SwiftUI
import AppKit

/// Format picker, live 20-line preview and save panel for task exports.
struct ExportSheet: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss

    @State private var format: ExportFormat = .markdown
    @State private var scopeID: UUID?
    @State private var previewText = ""
    @State private var snapshot: ExportSnapshot?
    @State private var exportedURL: URL?
    @State private var errorMessage: String?

    private var scope: ExportScope {
        scopeID.map { .project($0) } ?? .all
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("export.title")
                        .font(.system(size: 20, weight: .semibold))
                    Text("export.subtitle")
                        .font(.callout)
                        .foregroundStyle(.secondary)

                    Picker("export.format", selection: $format) {
                        ForEach(ExportFormat.allCases) { format in
                            Text(formatTitle(format)).tag(format)
                        }
                    }
                    .pickerStyle(.segmented)

                    Picker("export.scope", selection: $scopeID) {
                        Text("export.scope.all").tag(UUID?.none)
                        ForEach(model.projects) { project in
                            Text(project.name).tag(UUID?.some(project.id))
                        }
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("export.preview")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        ScrollView {
                            Text(previewText.isEmpty ? String(localized: "export.empty") : previewText)
                                .font(.system(.callout, design: .monospaced))
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(12)
                                .textSelection(.enabled)
                        }
                        .frame(height: 280)
                        .background(VeyraTheme.cardBackground)
                        .clipShape(RoundedRectangle(cornerRadius: VeyraRadius.control))
                        .overlay(
                            RoundedRectangle(cornerRadius: VeyraRadius.control)
                                .strokeBorder(VeyraTheme.separator)
                        )
                    }

                    if let errorMessage {
                        Label(errorMessage, systemImage: "exclamationmark.triangle")
                            .font(.callout)
                            .foregroundStyle(.red)
                    }

                    if let exportedURL {
                        HStack(spacing: 10) {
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
                        }
                        .padding(10)
                        .background(VeyraTheme.accentSoft)
                        .clipShape(RoundedRectangle(cornerRadius: VeyraRadius.control))
                    }
                }
                .padding(20)
            }

            Divider()

            HStack {
                Button("action.cancel") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Spacer()
                Button("export.button") { export() }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
                    .disabled((snapshot?.tasks.isEmpty ?? true))
            }
            .padding(16)
        }
        .frame(width: 700, height: 620)
        .onAppear {
            if case .project(let id) = model.selection, model.projects.contains(where: { $0.id == id }) {
                scopeID = id
            }
            regeneratePreview()
        }
        .onChange(of: format) { _, _ in regeneratePreview() }
        .onChange(of: scopeID) { _, _ in regeneratePreview() }
    }

    private func regeneratePreview() {
        let next = ExportService.snapshot(from: model, scope: scope)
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

        do {
            let data = ExportService.data(snapshot, format: format)
            try data.write(to: url, options: .atomic)
            exportedURL = url
            errorMessage = nil
        } catch {
            errorMessage = String(
                format: String(localized: "export.error.write"),
                error.localizedDescription
            )
        }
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
