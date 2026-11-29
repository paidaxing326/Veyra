import SwiftUI

struct SettingsDataView: View {
    @EnvironmentObject private var model: AppModel

    @State private var activeDataSheet: DataSheet?

    private enum DataSheet: String, Identifiable {
        case export
        case importCSV
        case importICal
        case backup
        case restore

        var id: String { rawValue }
    }

    var body: some View {
        SettingsPageLayout(titleKey: "settings.tab.data") {
            SettingsCard("settings.data") {
                VStack(alignment: .leading, spacing: 6) {
                    Button("settings.data.export") { activeDataSheet = .export }
                    Button("settings.data.importCSV") { activeDataSheet = .importCSV }
                    Button("settings.data.importICal") { activeDataSheet = .importICal }
                    Divider().opacity(0.5)
                    Button("settings.data.backup") { activeDataSheet = .backup }
                    Button("settings.data.restore") { activeDataSheet = .restore }
                }
                .controlSize(.small)
                .frame(maxWidth: .infinity, alignment: .leading)

                Text("settings.data.description")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
            }

            SettingsCard("settings.privacy") {
                Label("settings.privacy.description", systemImage: "lock.shield")
                    .font(.system(size: 11))

                Text("settings.dataLocation")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
            }
        }
        .sheet(item: $activeDataSheet) { sheet in
            switch sheet {
            case .export:
                ExportSheet()
                    .environmentObject(model)
            case .importCSV:
                ImportSheet(mode: .csv)
                    .environmentObject(model)
            case .importICal:
                ImportSheet(mode: .ical)
                    .environmentObject(model)
            case .backup:
                BackupRestoreSheet(mode: .backup)
                    .environmentObject(model)
            case .restore:
                BackupRestoreSheet(mode: .restore)
                    .environmentObject(model)
            }
        }
    }
}
