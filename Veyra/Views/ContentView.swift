import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var model: AppModel

    /// Trash is a detail mode, not a `SidebarSelection` case (that enum belongs to
    /// Workstream A). Selecting any list clears it.
    @State private var showingTrash = false

    var body: some View {
        NavigationSplitView {
            SidebarView(showingTrash: $showingTrash)
                .navigationSplitViewColumnWidth(min: 220, ideal: 260, max: 340)
        } detail: {
            HStack(spacing: 0) {
                if showingTrash {
                    TrashView()
                } else if model.showingCalendar {
                    CalendarView()
                } else {
                    TaskListView()
                }

                if let task = model.selectedTask {
                    Divider()
                    TaskDetailView(task: task)
                        .id(task.id)
                        .frame(minWidth: 340, idealWidth: 400, maxWidth: 480)
                }
            }
            .toolbar {
                ToolbarItemGroup(placement: .primaryAction) {
                    if model.currentFilter.supportsShowCompleted {
                        Button {
                            model.showCompleted.toggle()
                        } label: {
                            if model.showCompleted {
                                Label("toolbar.hideCompleted", systemImage: "checkmark.circle.fill")
                            } else {
                                Label("toolbar.showCompleted", systemImage: "checkmark.circle")
                            }
                        }
                        .help("toolbar.showCompleted.help")
                    }

                    Button {
                        model.showingCalendar.toggle()
                    } label: {
                        if model.showingCalendar {
                            Label("toolbar.list", systemImage: "list.bullet")
                        } else {
                            Label("toolbar.calendar", systemImage: "calendar")
                        }
                    }
                    .help("toolbar.calendar.help")

                    Button {
                        model.showingNewTask = true
                    } label: {
                        Label("action.newTask", systemImage: "plus")
                    }
                    .help("action.newTask.help")
                    .accessibilityIdentifier("toolbar.newTask")
                }
            }
        }
        .onChange(of: model.showCompleted) { _, _ in
            model.pruneSelection()
        }
        .onChange(of: model.selection) { _, _ in
            showingTrash = false
        }
        .frame(minWidth: 980, minHeight: 620)
        .sheet(isPresented: $model.showingNewTask) {
            QuickAddView()
                .environmentObject(model)
        }
        .alert(
            "error.general",
            isPresented: Binding(
                get: { model.errorMessage != nil },
                set: { if !$0 { model.errorMessage = nil } }
            )
        ) {
            Button("action.ok", role: .cancel) { model.errorMessage = nil }
        } message: {
            Text(model.errorMessage ?? "")
        }
        .confirmationDialog(
            "trash.confirm.title",
            isPresented: Binding(
                get: { model.taskPendingDeletion != nil },
                set: { if !$0 { model.taskPendingDeletion = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("action.moveToTrash", role: .destructive) {
                if let task = model.taskPendingDeletion {
                    model.softDeleteTask(task)
                }
                model.taskPendingDeletion = nil
            }
            Button("action.cancel", role: .cancel) {
                model.taskPendingDeletion = nil
            }
        } message: {
            Text("trash.confirm.message")
        }
    }
}
