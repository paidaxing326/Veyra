import SwiftUI

struct SidebarView: View {
    @EnvironmentObject private var model: AppModel
    @State private var newProjectName = ""
    @State private var newTagName = ""

    var body: some View {
        List(selection: $model.selection) {
            Section("Smart Lists") {
                Label("Inbox", systemImage: "tray")
                    .tag(SidebarSelection.inbox)
                Label("Today", systemImage: "sun.max")
                    .tag(SidebarSelection.today)
                Label("Next 7 Days", systemImage: "calendar")
                    .tag(SidebarSelection.upcoming)
                Label("All Tasks", systemImage: "checklist")
                    .tag(SidebarSelection.all)
            }

            Section("Projects") {
                ForEach(model.projects, id: \.id) { project in
                    Label(project.name, systemImage: "folder")
                        .tag(SidebarSelection.project(project.id))
                }
                .onDelete { offsets in
                    for index in offsets {
                        let project = model.projects[index]
                        model.deleteProject(project)
                    }
                }

                TextField("New Project", text: $newProjectName)
                    .textFieldStyle(.plain)
                    .onSubmit {
                        model.addProject(name: newProjectName)
                        newProjectName = ""
                    }
            }

            Section("Tags") {
                ForEach(model.tags, id: \.id) { tag in
                    Label("#\(tag.name)", systemImage: "tag")
                        .tag(SidebarSelection.tag(tag.id))
                }
                .onDelete { offsets in
                    for index in offsets {
                        let tag = model.tags[index]
                        model.deleteTag(tag)
                    }
                }

                TextField("New Tag", text: $newTagName)
                    .textFieldStyle(.plain)
                    .onSubmit {
                        model.addTag(name: newTagName)
                        newTagName = ""
                    }
            }
        }
        .listStyle(.sidebar)
        .navigationTitle("Veyra")
        .navigationSplitViewColumnWidth(min: 210, ideal: 250, max: 320)
    }
}
