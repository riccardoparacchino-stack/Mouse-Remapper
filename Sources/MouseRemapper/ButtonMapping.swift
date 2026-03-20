import Foundation

/// Maps a specific mouse button (3/4/5/etc.) to an action.
struct ButtonMapping: Codable, Hashable, Identifiable {
    /// Stable id so SwiftUI lists can diff reliably.
    var id: Int { mouseButton }

    var mouseButton: Int
    /// Simple, user-facing representation of the action to trigger (e.g. "cmd+shift+c").
    ///
    /// Step 5 will parse this into an actual keyboard shortcut and fire it.
    ///
    /// MVP supported format (produced by the UI in Step 6):
    /// `keyCode=<UInt16>;modifiers=<CGEventFlags.RawValue>`
    var action: String?

    init(mouseButton: Int, action: String? = nil) {
        self.mouseButton = mouseButton
        self.action = action
    }
}

