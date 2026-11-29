import SwiftUI

struct SettingsShortcutsView: View {
    @AppStorage(SettingsKeys.shortcutRevision) private var revision = 0

    @State private var recordingID: String?
    @State private var reservedError: String?
    @State private var pendingConflict: PendingConflict?
    @State private var showResetAll = false

    private struct PendingConflict: Identifiable {
        let id = UUID()
        let entry: ShortcutEntry
        let combo: ShortcutCombo
        let others: [ShortcutEntry]
    }

    private var usage: [String: [String]] {
        ShortcutStore.usage()
    }

    var body: some View {
        SettingsPageLayout(titleKey: "settings.tab.shortcuts") {
            Text("settings.shortcuts.hint")
                .font(.system(size: 10))
                .foregroundStyle(.secondary)

            Text("settings.shortcuts.globalHint")
                .font(.system(size: 10))
                .foregroundStyle(.secondary)

            ForEach(ShortcutDomain.allCases) { domain in
                SettingsCard(domain.titleKey) {
                    VStack(spacing: 0) {
                        ForEach(ShortcutCatalog.entries(in: domain)) { entry in
                            shortcutRow(entry)
                            if entry.id != ShortcutCatalog.entries(in: domain).last?.id {
                                Divider().opacity(0.5)
                            }
                        }
                    }
                }
            }

            SettingsCard(highlightKey: "settings.shortcuts.resetAll") {
                HStack {
                    Button("settings.shortcuts.resetAll", role: .destructive) {
                        showResetAll = true
                    }
                    .controlSize(.small)

                    Spacer()

                    Text("settings.shortcuts.resetAll.hint")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .alert(
            "settings.shortcuts.reserved.title",
            isPresented: Binding(
                get: { reservedError != nil },
                set: { if !$0 { reservedError = nil } }
            )
        ) {
            Button("action.ok", role: .cancel) { reservedError = nil }
        } message: {
            Text(reservedError ?? String(localized: "settings.shortcuts.reserved"))
        }
        .confirmationDialog(
            "settings.shortcuts.conflict.title",
            isPresented: Binding(
                get: { pendingConflict != nil },
                set: { if !$0 { pendingConflict = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("settings.shortcuts.conflict.useAnyway", role: .destructive) {
                if let pending = pendingConflict {
                    ShortcutStore.set(pending.combo, for: pending.entry)
                }
                pendingConflict = nil
                recordingID = nil
            }
            Button("action.cancel", role: .cancel) {
                pendingConflict = nil
            }
        } message: {
            if let pending = pendingConflict {
                Text(
                    String(
                        format: String(localized: "settings.shortcuts.conflict.message"),
                        pending.combo.displayString,
                        pending.others.map { VeyraL10n.text($0.titleKey, en: $0.titleKey, zh: $0.titleKey) }
                            .joined(separator: ", ")
                    )
                )
            }
        }
        .confirmationDialog(
            "settings.shortcuts.resetAll.title",
            isPresented: $showResetAll,
            titleVisibility: .visible
        ) {
            Button("settings.shortcuts.resetAll.confirm", role: .destructive) {
                ShortcutStore.resetAll()
            }
            Button("action.cancel", role: .cancel) {}
        } message: {
            Text("settings.shortcuts.resetAll.message")
        }
    }

    @ViewBuilder
    private func shortcutRow(_ entry: ShortcutEntry) -> some View {
        let combo = ShortcutStore.combo(for: entry)
        let isConflict = (usage[combo.storageString]?.count ?? 0) > 1
        let isRecording = recordingID == entry.id

        HStack(spacing: 10) {
            HStack(spacing: 5) {
                Text(LocalizedStringKey(entry.titleKey))
                    .font(.system(size: 12))
                    .foregroundStyle(isConflict ? .red : .primary)

                if entry.isGlobalHotkey {
                    Text("hotkey.systemLevel")
                        .font(.system(size: 8, weight: .semibold))
                        .foregroundStyle(VeyraTheme.accent)
                        .padding(.horizontal, 4)
                        .padding(.vertical, 1)
                        .background(Capsule().fill(VeyraTheme.accentSoft))
                }
            }

            Spacer()

            if isRecording {
                ShortcutRecorder { storage in
                    handleCapture(storage, for: entry)
                } onCancel: {
                    recordingID = nil
                }
                .frame(width: 170, height: 24)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .stroke(VeyraTheme.accent, lineWidth: 1)
                )
            } else {
                Text(combo.displayString)
                    .font(.system(size: 11, weight: .medium).monospacedDigit())
                    .foregroundStyle(isConflict ? .red : .secondary)
                    .frame(width: 170, alignment: .trailing)
            }

            if UserDefaults.standard.object(forKey: SettingsKeys.shortcut(entry.id)) != nil {
                Button {
                    ShortcutStore.reset(entry)
                } label: {
                    Image(systemName: "arrow.counterclockwise")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .help("settings.shortcuts.reset")
                .accessibilityLabel(Text("settings.shortcuts.reset"))
            } else {
                Color.clear.frame(width: 14, height: 12)
            }
        }
        .padding(.vertical, 5)
        .contentShape(Rectangle())
        .onTapGesture(count: 2) {
            recordingID = entry.id
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(LocalizedStringKey(entry.titleKey)))
        .accessibilityValue(Text(combo.displayString))
    }

    private func handleCapture(_ storage: String, for entry: ShortcutEntry) {
        guard let combo = ShortcutCombo(storage: storage) else { return }

        if combo.isReserved {
            reservedError = String(localized: "settings.shortcuts.reserved")
            recordingID = nil
            return
        }

        let others = ShortcutStore.conflictingEntries(for: combo, excluding: entry.id)
        if others.isEmpty {
            ShortcutStore.set(combo, for: entry)
            recordingID = nil
        } else {
            pendingConflict = PendingConflict(entry: entry, combo: combo, others: others)
        }
    }
}
