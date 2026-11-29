import SwiftUI
import AppKit
import UniformTypeIdentifiers

/// Three-step import wizard (SPRINT_M16 §4.3.6): file → mapping/preview → confirm,
/// then a progress phase and a summary report.
struct ImportSheet: View {
    let mode: ImportKind

    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss

    private enum Step: Int, Comparable {
        case file = 0
        case second = 1
        case confirm = 2
        case done = 3

        static func < (lhs: Step, rhs: Step) -> Bool { lhs.rawValue < rhs.rawValue }
    }

    // Source and analysis
    @State private var source: ImportSource?
    @State private var headers: [String] = []
    @State private var mappingSelections: [ImportField?] = []
    @State private var dateOrder: ImportDateOrder = .monthFirst
    @State private var delimiterChoice: Character?
    @State private var plan: ImportPlan?

    // Confirm
    @State private var strategy: ImportConflictStrategy = .skipDuplicates
    @State private var skipErrors = false
    @State private var overwriteAcknowledged = false

    // Progress / result
    @State private var step: Step = .file
    @State private var isImporting = false
    @State private var progress: Double = 0
    @State private var processedRows = 0
    @State private var totalRows = 0
    @State private var report: ImportReport?
    @State private var importTask: Task<Void, Never>?
    @State private var errorMessage: String?
    @State private var isDropTargeted = false

    private var isCSV: Bool { mode == .csv }

    private var secondStepTitle: String {
        isCSV ? ImportService.localized("import.step.mapping") : ImportService.localized("import.step.preview")
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            content
            Divider()
            footer
        }
        .frame(width: 760, height: 560)
        .onAppear { delimiterChoice = nil }
    }

    // MARK: Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(LocalizedStringKey(mode.titleKey))
                .font(.system(size: 18, weight: .semibold))
            stepIndicator
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
    }

    private var stepIndicator: some View {
        HStack(spacing: 8) {
            stepDot(1, label: "import.step.file")
            stepLine
            stepDot(2, label: isCSV ? "import.step.mapping" : "import.step.preview")
            stepLine
            stepDot(3, label: "import.step.confirm")
        }
    }

    private var stepLine: some View {
        Rectangle()
            .fill(VeyraTheme.separator)
            .frame(height: 1)
            .frame(maxWidth: 40)
    }

    private func stepDot(_ number: Int, label: String) -> some View {
        let active = number == currentStepNumber
        return HStack(spacing: 6) {
            Text(String(number))
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(active ? Color.white : Color.secondary)
                .frame(width: 16, height: 16)
                .background(Circle().fill(active ? VeyraTheme.accent : Color.primary.opacity(0.12)))
            Text(LocalizedStringKey(label))
                .font(.system(size: 11, weight: active ? .medium : .regular))
                .foregroundStyle(active ? Color.primary : Color.secondary)
        }
    }

    private var currentStepNumber: Int {
        switch step {
        case .file: 1
        case .second: 2
        case .confirm, .done: 3
        }
    }

    // MARK: Content

    @ViewBuilder
    private var content: some View {
        if isImporting {
            progressPane
        } else if let report {
            reportPane(report)
        } else {
            switch step {
            case .file:
                filePane
            case .second:
                if isCSV {
                    mappingPane
                } else {
                    previewPane
                }
            case .confirm:
                confirmPane
            case .done:
                EmptyView()
            }
        }
    }

    // MARK: Step 1 — file

    private var filePane: some View {
        VStack(spacing: 14) {
            dropZone
                .frame(maxWidth: .infinity, maxHeight: 190)

            if let errorMessage {
                Label(errorMessage, systemImage: "exclamationmark.triangle")
                    .font(.callout)
                    .foregroundStyle(.red)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            if let source {
                sourceCard(source)
            } else {
                Text(ImportService.localized("import.file.hint"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
    }

    private var dropZone: some View {
        Button(action: chooseFile) {
            VStack(spacing: 8) {
                Image(systemName: isCSV ? "doc.badge.arrow.up" : "calendar.badge.clock")
                    .font(.system(size: 26, weight: .light))
                    .foregroundStyle(VeyraTheme.accent)
                Text(ImportService.localized("import.drop.title"))
                    .font(.system(size: 13, weight: .medium))
                Text(ImportService.localized("import.drop.hint"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(ImportService.localized("import.step.file"))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(VeyraTheme.accent)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 24)
            .background(
                RoundedRectangle(cornerRadius: VeyraRadius.card, style: .continuous)
                    .fill(isDropTargeted ? VeyraTheme.accentSoft : VeyraTheme.cardBackground)
            )
            .overlay(
                RoundedRectangle(cornerRadius: VeyraRadius.card, style: .continuous)
                    .strokeBorder(
                        isDropTargeted ? VeyraTheme.accent : VeyraTheme.separator,
                        style: StrokeStyle(lineWidth: 1, dash: [5, 4])
                    )
            )
        }
        .buttonStyle(.plain)
        .onDrop(of: [UTType.fileURL], isTargeted: $isDropTargeted) { providers in
            handleDrop(providers)
        }
    }

    private func sourceCard(_ source: ImportSource) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "doc.text")
                    .foregroundStyle(VeyraTheme.accent)
                Text(source.fileName)
                    .font(.system(size: 13, weight: .medium))
                    .lineLimit(1)
                    .truncationMode(.middle)
                Spacer()
                Text(ByteCountFormatter.string(fromByteCount: Int64(source.fileSize), countStyle: .file))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Divider()

            HStack(spacing: 18) {
                LabeledContent {
                    Text(source.encoding.displayName)
                        .font(.caption)
                } label: {
                    Text(ImportService.localized("import.file.encoding"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                if isCSV {
                    if let delimiter = effectiveDelimiter {
                        LabeledContent {
                            Text(delimiterLabel(delimiter))
                                .font(.caption)
                        } label: {
                            Text(ImportService.localized("import.file.delimiter"))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    } else {
                        delimiterPicker
                    }
                }
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: VeyraRadius.control, style: .continuous)
                .fill(VeyraTheme.cardBackground)
        )
        .overlay(
            RoundedRectangle(cornerRadius: VeyraRadius.control, style: .continuous)
                .strokeBorder(VeyraTheme.separator)
        )
    }

    private var delimiterPicker: some View {
        HStack(spacing: 6) {
            Text(ImportService.localized("import.file.delimiter"))
                .font(.caption)
                .foregroundStyle(.secondary)
            Picker("", selection: $delimiterChoice) {
                Text(ImportService.localized("import.delimiter.comma")).tag(Character?(","))
                Text(ImportService.localized("import.delimiter.semicolon")).tag(Character?(";"))
                Text(ImportService.localized("import.delimiter.tab")).tag(Character?("\t"))
            }
            .labelsHidden()
            .frame(width: 130)
            .onChange(of: delimiterChoice) { _, _ in reloadSource() }
        }
    }

    // MARK: Step 2 — CSV mapping

    private var mappingPane: some View {
        VStack(spacing: 12) {
            if let errorMessage {
                Label(errorMessage, systemImage: "exclamationmark.triangle")
                    .font(.caption)
                    .foregroundStyle(.red)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            HStack(alignment: .top, spacing: 16) {
                // Left: CSV header → Veyra field
                VStack(alignment: .leading, spacing: 6) {
                    Text(ImportService.localized("import.mapping.title"))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    ScrollView {
                        VStack(spacing: 0) {
                            ForEach(Array(headers.enumerated()), id: \.offset) { index, header in
                                mappingRow(index: index, header: header)
                            }
                        }
                    }
                    .frame(maxHeight: 300)
                }
                .frame(width: 300, alignment: .leading)

                Divider()

                // Right: parsed preview
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(ImportService.localized("import.preview.title"))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        Spacer()
                        dateOrderPicker
                    }
                    previewTable
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            if let plan {
                Text(ImportService.localized("import.summary.rows", plan.totalRows))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
    }

    private func mappingRow(index: Int, header: String) -> some View {
        let field = index < mappingSelections.count ? mappingSelections[index] : nil
        let isRequired = field?.isRequired ?? false

        return HStack(spacing: 8) {
            Text(header.isEmpty ? ImportService.localized("import.mapping.unnamedColumn", index + 1) : header)
                .font(.system(size: 11))
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(width: 120, alignment: .leading)

            if isRequired {
                Text(ImportService.localized("import.required"))
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(.red)
                    .fixedSize()
            }

            Spacer(minLength: 4)

            Picker("", selection: Binding(
                get: { field },
                set: { updateMapping(index: index, field: $0) }
            )) {
                Text(ImportService.localized("import.mapping.ignore")).tag(ImportField?.none)
                ForEach(ImportField.allCases) { candidate in
                    Text(candidate.displayName).tag(ImportField?.some(candidate))
                }
            }
            .labelsHidden()
            .frame(width: 145)
        }
        .padding(.vertical, 3)
        .background(
            RoundedRectangle(cornerRadius: 5)
                .fill(isRequired && field == nil ? Color.red.opacity(0.08) : Color.clear)
        )
    }

    private var dateOrderPicker: some View {
        HStack(spacing: 6) {
            Text(ImportService.localized("import.dateOrder"))
                .font(.caption2)
                .foregroundStyle(.secondary)
            Picker("", selection: $dateOrder) {
                Text(ImportService.localized("import.dateOrder.monthFirst")).tag(ImportDateOrder.monthFirst)
                Text(ImportService.localized("import.dateOrder.dayFirst")).tag(ImportDateOrder.dayFirst)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(width: 130)
            .onChange(of: dateOrder) { _, _ in rebuildPlan() }
        }
    }

    // MARK: Step 2 — preview table

    private var previewTable: some View {
        ScrollView([.horizontal, .vertical]) {
            Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 0) {
                GridRow {
                    Text(ImportService.localized("import.preview.row"))
                    Text(ImportField.title.displayName)
                    Text(ImportService.localized("import.preview.due"))
                    Text(ImportService.localized("import.preview.priority"))
                    Text(ImportService.localized("import.preview.project"))
                    Text(ImportService.localized("import.preview.status"))
                    Text(ImportService.localized("import.preview.error"))
                }
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)

                Divider()

                ForEach(plan?.records.prefix(20) ?? [], id: \.id) { record in
                    previewRow(record)
                    Divider()
                }
            }
            .padding(.vertical, 4)
        }
        .frame(maxHeight: 300)
        .background(
            RoundedRectangle(cornerRadius: VeyraRadius.control, style: .continuous)
                .fill(VeyraTheme.cardBackground)
        )
        .overlay(
            RoundedRectangle(cornerRadius: VeyraRadius.control, style: .continuous)
                .strokeBorder(VeyraTheme.separator)
        )
    }

    private func previewRow(_ record: ImportRecord) -> some View {
        let hasError = record.hasErrors
        let firstError = record.issues.first { $0.severity == .error }

        return GridRow {
            Text(String(record.row))
                .font(.caption2.monospacedDigit())
                .foregroundStyle(hasError ? .red : .secondary)
            Text(record.title)
                .font(.caption2)
                .lineLimit(1)
                .foregroundStyle(hasError ? .red : .primary)
            Text(record.dueDate.map(ExportService.dateOnlyString) ?? "—")
                .font(.caption2.monospacedDigit())
                .foregroundStyle(hasError ? .red : .secondary)
            Text(record.priority == 0 ? "—" : String(record.priority))
                .font(.caption2.monospacedDigit())
                .foregroundStyle(hasError ? .red : .secondary)
            Text(record.projectName ?? ImportService.localized("export.inbox"))
                .font(.caption2)
                .lineLimit(1)
                .foregroundStyle(hasError ? .red : .secondary)
            Text(statusLabel(record.status))
                .font(.caption2)
                .foregroundStyle(hasError ? .red : .secondary)
            Text(firstError?.displayText ?? "")
                .font(.caption2)
                .foregroundStyle(.red)
                .lineLimit(1)
                .frame(maxWidth: 180, alignment: .leading)
        }
        .padding(.vertical, 3)
    }

    // MARK: Step 2 — iCal preview

    private var previewPane: some View {
        VStack(spacing: 14) {
            if let errorMessage {
                Label(errorMessage, systemImage: "exclamationmark.triangle")
                    .font(.callout)
                    .foregroundStyle(.red)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            if let plan {
                HStack(spacing: 12) {
                    statTile(
                        ImportService.localized("import.ical.events"),
                        String(plan.totalRows)
                    )
                    statTile(
                        ImportService.localized("import.ical.parsed"),
                        String(plan.validRecords.count)
                    )
                    statTile(
                        ImportService.localized("import.ical.downgraded"),
                        String(plan.downgradedCount)
                    )
                    statTile(
                        ImportService.localized("import.report.errors.short"),
                        String(plan.errorCount)
                    )
                }

                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(plan.records.prefix(20), id: \.id) { record in
                            eventRow(record)
                            Divider()
                        }
                    }
                }
                .background(
                    RoundedRectangle(cornerRadius: VeyraRadius.control, style: .continuous)
                        .fill(VeyraTheme.cardBackground)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: VeyraRadius.control, style: .continuous)
                        .strokeBorder(VeyraTheme.separator)
                )
            } else {
                Spacer()
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
    }

    private func statTile(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(size: 18, weight: .semibold).monospacedDigit())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: VeyraRadius.control, style: .continuous)
                .fill(VeyraTheme.cardBackground)
        )
        .overlay(
            RoundedRectangle(cornerRadius: VeyraRadius.control, style: .continuous)
                .strokeBorder(VeyraTheme.separator)
        )
    }

    private func eventRow(_ record: ImportRecord) -> some View {
        HStack(spacing: 10) {
            Text(record.title)
                .font(.callout)
                .lineLimit(1)
                .foregroundStyle(record.hasErrors ? .red : .primary)
            Spacer()
            if let due = record.dueDate {
                Text(record.isAllDay ? ExportService.dateOnlyString(due) : ExportService.dateTimeString(due))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            Text(statusLabel(record.status))
                .font(.caption2)
                .foregroundStyle(.secondary)
            if record.recurrence != nil {
                Image(systemName: "repeat")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            if !record.tags.isEmpty {
                Text(record.tags.map { "#" + $0 }.joined(separator: " "))
                    .font(.caption2)
                    .foregroundStyle(VeyraTheme.accent)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
    }

    // MARK: Step 3 — confirm

    private var confirmPane: some View {
        VStack(alignment: .leading, spacing: 16) {
            if let errorMessage {
                Label(errorMessage, systemImage: "exclamationmark.triangle")
                    .font(.callout)
                    .foregroundStyle(.red)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text(ImportService.localized("import.conflict.title"))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                ForEach(ImportConflictStrategy.allCases) { candidate in
                    Button {
                        strategy = candidate
                        overwriteAcknowledged = false
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: strategy == candidate ? "largecircle.fill.circle" : "circle")
                                .font(.system(size: 11))
                                .foregroundStyle(strategy == candidate ? VeyraTheme.accent : Color.secondary)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(ImportService.localized(candidate.localizationKey))
                                    .font(.system(size: 12))
                                    .foregroundStyle(.primary)
                                Text(strategyDetail(candidate))
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }

            if strategy == .overwrite, let plan, plan.conflictCount > 0 {
                VStack(alignment: .leading, spacing: 8) {
                    Label(
                        ImportService.localized("import.confirm.overwriteWarning", plan.conflictCount),
                        systemImage: "exclamationmark.triangle"
                    )
                    .font(.caption)
                    .foregroundStyle(.orange)

                    Toggle(isOn: $overwriteAcknowledged) {
                        Text(ImportService.localized("import.confirm.overwriteAcknowledge"))
                            .font(.caption)
                    }
                    .toggleStyle(.checkbox)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: VeyraRadius.control, style: .continuous)
                        .fill(Color.orange.opacity(0.08))
                )
            }

            if let plan, plan.errorCount > 0 {
                Toggle(isOn: $skipErrors) {
                    Text(ImportService.localized("import.skipErrors"))
                        .font(.callout)
                }
                .toggleStyle(.checkbox)
            }

            if let plan {
                summaryRow(plan)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
    }

    private func strategyDetail(_ candidate: ImportConflictStrategy) -> String {
        switch candidate {
        case .skipDuplicates: ImportService.localized("import.conflict.skip.detail")
        case .overwrite: ImportService.localized("import.conflict.overwrite.detail")
        case .createNew: ImportService.localized("import.conflict.create.detail")
        }
    }

    private func summaryRow(_ plan: ImportPlan) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Divider()
            HStack(spacing: 16) {
                summaryItem("import.summary.rows", plan.totalRows)
                summaryItem("import.summary.conflicts", plan.conflictCount)
                summaryItem("import.summary.invalid", plan.invalidRowCount)
                summaryItem("import.summary.warnings", plan.warningCount)
            }
        }
    }

    private func summaryItem(_ key: String, _ value: Int) -> some View {
        Text(ImportService.localized(key, value))
            .font(.caption)
            .foregroundStyle(.secondary)
    }

    // MARK: Progress

    private var progressPane: some View {
        VStack(spacing: 14) {
            Spacer()
            ProgressView(value: progress)
                .frame(width: 360)
                .accessibilityLabel(Text(ImportService.localized("import.progress")))
            Text(ImportService.localized("import.progress.rows", processedRows, totalRows))
                .font(.callout.monospacedDigit())
                .foregroundStyle(.secondary)
            Text(ImportService.localized("import.progress.hint"))
                .font(.caption)
                .foregroundStyle(.tertiary)
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: Done

    private func reportPane(_ report: ImportReport) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Label(ImportService.localized("import.report.title"), systemImage: "checkmark.seal.fill")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.green)

            HStack(spacing: 12) {
                reportTile("import.report.success", report.imported, tint: .green)
                reportTile("import.report.skipped", report.skipped, tint: .secondary)
                reportTile("import.report.errors", report.errors, tint: report.errors > 0 ? .red : .secondary)
                reportTile("import.report.warnings", report.warnings, tint: report.warnings > 0 ? .orange : .secondary)
            }

            if report.downgraded > 0 {
                Text(ImportService.localized("export.warning.downgraded", report.downgraded))
                    .font(.caption)
                    .foregroundStyle(.orange)
            }

            if !report.createdProjects.isEmpty || !report.createdTags.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    if !report.createdProjects.isEmpty {
                        Text(ImportService.localized("import.report.createdProjects", report.createdProjects.joined(separator: ", ")))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    if !report.createdTags.isEmpty {
                        Text(ImportService.localized("import.report.createdTags", report.createdTags.joined(separator: ", ")))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            if let snapshotURL = report.snapshotURL {
                Label(
                    ImportService.localized("backup.restoreSnapshotSaved", snapshotURL.lastPathComponent),
                    systemImage: "clock.arrow.circlepath"
                )
                .font(.caption)
                .foregroundStyle(.secondary)
            }

            if !report.issues.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text(ImportService.localized("import.report.issueList"))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    ScrollView {
                        VStack(alignment: .leading, spacing: 2) {
                            ForEach(Array(report.issues.prefix(50).enumerated()), id: \.offset) { _, issue in
                                Text(issue.displayText)
                                    .font(.caption2)
                                    .foregroundStyle(issue.severity == .error ? .red : .orange)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                    }
                    .frame(maxHeight: 150)
                }
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
    }

    private func reportTile(_ key: String, _ value: Int, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(ImportService.localized(key, value))
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(String(value))
                .font(.system(size: 18, weight: .semibold).monospacedDigit())
                .foregroundStyle(tint)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: VeyraRadius.control, style: .continuous)
                .fill(VeyraTheme.cardBackground)
        )
        .overlay(
            RoundedRectangle(cornerRadius: VeyraRadius.control, style: .continuous)
                .strokeBorder(VeyraTheme.separator)
        )
    }

    // MARK: Footer

    private var footer: some View {
        HStack(spacing: 12) {
            if isImporting {
                Button(ImportService.localized("action.cancel")) { cancelImport() }
                Spacer()
            } else {
                Button(ImportService.localized("action.cancel")) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Spacer()

                if step == .done {
                    if let report, !report.issues.isEmpty {
                        Button(ImportService.localized("import.report.export")) { exportErrorReport() }
                    }
                    Button(ImportService.localized("action.done")) { dismiss() }
                        .buttonStyle(.borderedProminent)
                        .keyboardShortcut(.defaultAction)
                } else {
                    if step > .file {
                        Button(ImportService.localized("action.back")) { step = step == .confirm ? .second : .file }
                    }

                    if step == .confirm {
                        Button(ImportService.localized("import.confirm.button")) { startImport() }
                            .buttonStyle(.borderedProminent)
                            .keyboardShortcut(.defaultAction)
                            .disabled(!canImport)
                    } else {
                        Button(ImportService.localized("action.next")) { advance() }
                            .buttonStyle(.borderedProminent)
                            .keyboardShortcut(.defaultAction)
                            .disabled(!canAdvance)
                    }
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
    }

    // MARK: State helpers

    private var effectiveDelimiter: Character? {
        delimiterChoice ?? source?.delimiter
    }

    private var canAdvance: Bool {
        guard let source else { return false }
        guard errorMessage == nil else { return false }
        if isCSV {
            guard effectiveDelimiter != nil else { return false }
            guard step == .file else { return plan != nil && (plan?.totalRows ?? 0) > 0 }
            return true
        }
        return step == .file ? true : (plan != nil && (plan?.totalRows ?? 0) > 0)
    }

    private var canImport: Bool {
        guard let plan, plan.totalRows > 0 else { return false }
        if plan.errorCount > 0, !skipErrors { return false }
        if strategy == .overwrite, plan.conflictCount > 0, !overwriteAcknowledged { return false }
        return true
    }

    private func advance() {
        if step == .file {
            rebuildPlan()
            step = .second
        } else if step == .second {
            step = .confirm
        }
    }

    // MARK: Actions

    private func chooseFile() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [mode.utType, .plainText]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.resolvesAliases = true

        guard panel.runModal() == .OK, let url = panel.url else { return }
        load(url: url)
    }

    private func handleDrop(_ providers: [NSItemProvider]) -> Bool {
        guard let provider = providers.first else { return false }
        provider.loadObject(ofClass: URL.self) { url, _ in
            guard let url else { return }
            Task { @MainActor in
                load(url: url)
            }
        }
        return true
    }

    private func load(url: URL) {
        sourceURL = url
        do {
            let data = try Data(contentsOf: url)
            let next = try ImportService.load(
                data,
                fileName: url.lastPathComponent,
                kind: mode,
                delimiter: delimiterChoice
            )
            source = next
            sourceURL = url
            errorMessage = nil
            resetAnalysis()

            if isCSV {
                let table = ImportService.parseCSV(next.text, delimiter: effectiveDelimiter ?? ",")
                headers = table.headers
                let mapping = ImportService.autoMapping(headers: table.headers)
                var selections = mapping.selections
                while selections.count < table.headers.count { selections.append(nil) }
                mappingSelections = selections
                if table.headers.isEmpty {
                    errorMessage = ImportService.localized("import.error.header")
                }
            }
            rebuildPlan()
        } catch {
            source = nil
            plan = nil
            headers = []
            errorMessage = (error as? ImportError)?.errorDescription ?? error.localizedDescription
        }
    }

    private func resetAnalysis() {
        plan = nil
        report = nil
        overwriteAcknowledged = false
    }

    private func reloadSource() {
        guard let url = sourceURL else { return }
        load(url: url)
    }

    @State private var sourceURL: URL?

    private func updateMapping(index: Int, field: ImportField?) {
        guard index < mappingSelections.count else { return }
        if let field, let existing = mappingSelections.firstIndex(where: { $0 == field }), existing != index {
            mappingSelections[existing] = nil
        }
        mappingSelections[index] = field
        rebuildPlan()
    }

    private func rebuildPlan() {
        guard let source else {
            plan = nil
            return
        }
        do {
            if isCSV {
                let mapping = ImportMapping(selections: mappingSelections)
                plan = try ImportService.planCSV(
                    source: source,
                    mapping: mapping,
                    dateOrder: dateOrder,
                    in: model.container
                )
            } else {
                plan = try ImportService.planICal(source: source, in: model.container)
            }
            errorMessage = nil
        } catch {
            plan = nil
            errorMessage = (error as? ImportError)?.errorDescription ?? error.localizedDescription
        }
    }

    private func startImport() {
        guard let plan, !isImporting else { return }
        isImporting = true
        progress = 0
        processedRows = 0
        totalRows = skipErrors ? plan.validRecords.count : plan.totalRows
        errorMessage = nil

        let options = ImportOptions(strategy: strategy, skipInvalidRows: skipErrors)

        importTask = Task { @MainActor in
            do {
                let result = try await model.importTasks(plan, options: options) { processed, total in
                    processedRows = processed
                    totalRows = total
                    progress = total > 0 ? Double(processed) / Double(total) : 0
                }
                report = result
                progress = 1
                step = .done
            } catch let error as ImportError {
                errorMessage = error.errorDescription
            } catch {
                errorMessage = error.localizedDescription
            }
            isImporting = false
        }
    }

    private func cancelImport() {
        importTask?.cancel()
    }

    private func exportErrorReport() {
        guard let report else { return }
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "Veyra-Import-Errors.csv"
        panel.allowedContentTypes = [UTType(filenameExtension: "csv") ?? .commaSeparatedText]
        panel.canCreateDirectories = true

        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try ImportService.errorReportData(report.issues).write(to: url, options: .atomic)
        } catch {
            errorMessage = ImportService.localized("import.error.write", error.localizedDescription)
        }
    }

    // MARK: Formatting

    private func delimiterLabel(_ delimiter: Character) -> String {
        switch delimiter {
        case ",": ImportService.localized("import.delimiter.comma")
        case ";": ImportService.localized("import.delimiter.semicolon")
        case "\t": ImportService.localized("import.delimiter.tab")
        default: String(delimiter)
        }
    }

    private func statusLabel(_ status: ImportStatus) -> String {
        switch status {
        case .normal: ImportService.localized("import.status.normal")
        case .completed: ImportService.localized("import.status.completed")
        case .wontDo: ImportService.localized("import.status.wontDo")
        case .trashed: ImportService.localized("import.status.trashed")
        }
    }
}
