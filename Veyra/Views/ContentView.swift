import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        NavigationSplitView {
            SidebarView()
                .navigationSplitViewColumnWidth(min: 210, ideal: 250, max: 320)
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
                        .frame(minWidth: 320, idealWidth: 380, maxWidth: 460)
                }
            }
            .toolbar {
                ToolbarItemGroup(placement: .primaryAction) {
                    Button {
                        model.showingCalendar.toggle()
                    } label: {
                        Label("Calendar", systemImage: model.showingCalendar ? "list.bullet" : "calendar")
                    }
                    .help("Toggle calendar view")

                    Button {
                        model.showingNewTask = true
                    } label: {
                        Label("New Task", systemImage: "plus")
                    }
                    .help("Create a new task")
                }
            }
        }
        .sheet(isPresented: $model.showingNewTask) {
            QuickAddView()
                .environmentObject(model)
        }
        .alert(
            "Something went wrong",
            isPresented: Binding(
                get: { model.errorMessage != nil },
                set: { if !$0 { model.errorMessage = nil } }
            )
        ) {
            Button("OK", role: .cancel) { model.errorMessage = nil }
        } message: {
            Text(model.errorMessage ?? "")
        }
    }
}
