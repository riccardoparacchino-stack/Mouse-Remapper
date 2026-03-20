import SwiftUI

@main
struct MouseRemapperApp: App {
    @NSApplicationDelegateAdaptor(StatusBarAppDelegate.self) private var appDelegate

    var body: some Scene {
        // No WindowGroup: UI is hosted inside an NSPopover in the status bar.
        Settings { EmptyView() }
    }
}

