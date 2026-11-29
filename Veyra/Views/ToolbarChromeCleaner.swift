import SwiftUI
import AppKit

/// Removes chrome that SwiftUI's `NavigationSplitView` injects into the window toolbar
/// but that TickTick does not have:
///
/// - the stock "toggle sidebar" item (we ship our own ⌘⇧S command), and
/// - the empty `splitViewSeparator` pill, which renders as a stray circle between the
///   window title and the surface controls.
///
/// Doing this from `viewDidMoveToWindow` catches every window, including ones created
/// after launch (and every offscreen window used by the screenshot generator).
struct ToolbarChromeCleaner: NSViewRepresentable {
    func makeNSView(context: Context) -> Cleaner { Cleaner() }
    func updateNSView(_ nsView: Cleaner, context: Context) {}

    final class Cleaner: NSView {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            DispatchQueue.main.async { [weak self] in self?.clean() }
        }

        private func clean() {
            guard let window, let toolbar = window.toolbar else { return }
            let stockToggle = NSToolbarItem.Identifier(
                "com.apple.SwiftUI.navigationSplitView.toggleSidebar"
            )
            let indices = toolbar.items.indices.filter { index in
                let item = toolbar.items[index]
                return item.itemIdentifier == stockToggle
                    || item.itemIdentifier.rawValue.hasPrefix("com.apple.SwiftUI.splitViewSeparator")
            }
            for index in indices.reversed() {
                toolbar.removeItem(at: index)
            }
        }
    }
}
