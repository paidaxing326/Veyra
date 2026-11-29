import SwiftUI

/// The floating detail card TickTick shows over the matrix and the board when a task
/// is clicked.
///
/// Those surfaces are full-bleed (no inspector column), so a selection has nowhere to
/// land in the four-pane sense. TickTick answers with a card that floats over the
/// right edge of the canvas, with a scrim that dismisses it on click. Veyra mirrors
/// that instead of silently ignoring the click (UI/UX audit SY-9).
struct FloatingTaskDetailCard: View {
    @EnvironmentObject private var model: AppModel

    /// The task to show, or `nil` when the surface has no selection.
    let task: TaskItem?
    var width: CGFloat = 380

    var body: some View {
        ZStack(alignment: .trailing) {
            if let task {
                // An invisible scrim keeps the canvas visible but makes "click
                // anywhere else to close" work, like TickTick's card.
                Color.black.opacity(0.001)
                    .contentShape(Rectangle())
                    .onTapGesture { model.selectedTaskID = nil }
                    .transition(.opacity)

                TaskDetailView(task: task)
                    .id(task.id)
                    .frame(width: width)
                    .frame(maxHeight: .infinity)
                    .background(VeyraTheme.cardBackground)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .shadow(color: .black.opacity(0.16), radius: 22, y: 8)
                    .padding(.vertical, 16)
                    .padding(.trailing, 16)
                    .transition(.move(edge: .trailing).combined(with: .opacity))
                    .zIndex(10)
                    .accessibilityIdentifier("floatingTaskDetail")
            }
        }
        .animation(.easeOut(duration: 0.18), value: task?.id)
    }
}

extension View {
    /// Overlays `FloatingTaskDetailCard` when `task` is non-nil.
    func floatingTaskDetail(_ task: TaskItem?, width: CGFloat = 380) -> some View {
        overlay {
            FloatingTaskDetailCard(task: task, width: width)
        }
    }
}
