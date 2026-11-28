import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        NavigationSplitView {
            SidebarView()
                .navigationSplitViewColumnWidth(min: 220, ideal: 260, max: 340)
        } detail: {
            HStack(spacing: 0) {
                if model.showingCalendar {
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
            "detail.delete.confirm.title",
            isPresented: Binding(
                get: { model.taskPendingDeletion != nil },
                set: { if !$0 { model.taskPendingDeletion = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("action.delete", role: .destructive) {
                model.confirmDeletePendingTask()
            }
            Button("action.cancel", role: .cancel) {
                model.taskPendingDeletion = nil
            }
        } message: {
            Text("detail.delete.confirm.message")
        }
    }
}
