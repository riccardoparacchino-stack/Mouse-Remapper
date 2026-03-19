import Foundation
import AppKit
import SwiftUI
import Combine
import ApplicationServices

/// Menu bar host for the MVP.
final class StatusBarAppDelegate: NSObject, NSApplicationDelegate {
    private let statusBar = NSStatusBar.system
    private let presetStore = PresetStore()

    private(set) var state = AppState()
    private var mappingEngine: MappingEngine?
    private var eventManager: EventManager?

    private var statusItem: NSStatusItem?
    private var popover: NSPopover?
    private var editorWindow: NSWindow?

    private var cancellables = Set<AnyCancellable>()

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Keep the app as a menu-bar utility (no Dock icon).
        NSApp.setActivationPolicy(.accessory)

        // Load presets and apply the last-used preset so mappings are ready on launch.
        state.presets = presetStore.loadPresets()
        state.lastUsedPresetId = presetStore.loadLastUsedPresetId()
        if let lastUsedId = state.lastUsedPresetId,
           let preset = state.presets.first(where: { $0.id == lastUsedId }) {
            state.mappings = preset.mappings
        }

        mappingEngine = MappingEngine(appState: state)
        eventManager = EventManager(appState: state, mappingEngine: mappingEngine)

        // React to changes in accessibility trust and the user-controlled enable flag.
        state.$accessibilityTrusted
            .removeDuplicates()
            .combineLatest(state.$remappingEnabled.removeDuplicates())
            .sink { [weak self] trusted, enabled in
                guard let self else { return }
                if trusted && enabled {
                    self.eventManager?.start()
                } else {
                    self.eventManager?.stop()
                }
            }
            .store(in: &cancellables)

        state.accessibilityTrusted = AXIsProcessTrusted()

        installStatusItem()
        installPopover()
    }

    @objc private func togglePopover(_ sender: Any?) {
        guard let button = statusItem?.button, let popover else { return }

        if popover.isShown {
            popover.performClose(nil)
        } else {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        }
    }

    private func installStatusItem() {
        let item = statusBar.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.title = "Mouse Remapper"
        item.button?.action = #selector(togglePopover(_:))
        item.button?.target = self

        statusItem = item
    }

    private func installPopover() {
        let pop = NSPopover()
        pop.behavior = .transient
        pop.contentSize = NSSize(width: 420, height: 320)

        pop.contentViewController = NSHostingController(
            rootView: StatusBarPresetsView(
                onEditPreset: { [weak self] preset in
                    self?.openEditorWindow(initialPreset: preset)
                },
                onCreatePreset: { [weak self] in
                    self?.openEditorWindow(initialPreset: nil)
                }
            )
                .environmentObject(state)
        )

        popover = pop
    }

    private func openEditorWindow(initialPreset: Preset?) {
        if let window = editorWindow {
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            NotificationCenter.default.post(
                name: .mouseRemapperOpenPresetInEditor,
                object: initialPreset
            )
            return
        }

        let contentView = PresetEditorView(initialPreset: initialPreset)
            .environmentObject(state)

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 520, height: 420),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.center()
        window.title = "Mouse Remapper"
        window.contentView = NSHostingView(rootView: contentView)

        editorWindow = window

        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }
}

