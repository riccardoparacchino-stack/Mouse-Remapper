import Foundation
import CoreGraphics
import os.log

/// Maps intercepted mouse button presses to configured actions.
///
/// Step 5 MVP behavior:
/// - If a mapping exists for the pressed mouse button, synthesize the keyboard shortcut.
/// - Return `true` so `EventManager` can suppress the original mouse event.
final class MappingEngine {
    private static let logger = Logger(subsystem: "MouseRemapper", category: "MappingEngine")

    private weak var appState: AppState?

    init(appState: AppState) {
        self.appState = appState
    }

    func handleMouseButtonDown(_ button: Int) -> Bool {
        // Do not intercept/suppress when remapping is disabled.
        if appState?.remappingEnabled == false { return false }

        guard let mapping = appState?.mappings.first(where: { $0.mouseButton == button }) else {
            return false
        }
        guard let action = mapping.action, !action.isEmpty else {
            return false
        }

        triggerKeyboardShortcut(from: action)
        return true
    }

    /// Parses an action string and posts a keyDown/keyUp pair.
    ///
    /// Currently supported MVP format:
    /// - `keyCode=<UInt16>;modifiers=<CGEventFlagsRawValue>`
    ///
    /// Example:
    /// - `keyCode=8;modifiers=1048576`
    private func triggerKeyboardShortcut(from action: String) {
        guard let parsed = parseKeyCommand(action) else {
            MappingEngine.logger.error("Could not parse action string: \(action, privacy: .public)")
            return
        }

        let source = CGEventSource(stateID: .combinedSessionState)
        let flags = CGEventFlags(rawValue: parsed.modifiers)

        guard let keyDown = CGEvent(keyboardEventSource: source, virtualKey: parsed.keyCode, keyDown: true) else {
            return
        }
        keyDown.flags = flags
        keyDown.post(tap: .cghidEventTap)

        guard let keyUp = CGEvent(keyboardEventSource: source, virtualKey: parsed.keyCode, keyDown: false) else {
            return
        }
        keyUp.flags = flags
        keyUp.post(tap: .cghidEventTap)
    }

    private struct ParsedKeyCommand {
        let keyCode: UInt16
        let modifiers: UInt64
    }

    private func parseKeyCommand(_ action: String) -> ParsedKeyCommand? {
        // Split on ';' or ',' to be forgiving.
        let tokens = action.split(whereSeparator: { $0 == ";" || $0 == "," })
        var keyCode: UInt16?
        var modifiers: UInt64?

        for token in tokens {
            let kv = token.split(separator: "=", maxSplits: 1)
            guard kv.count == 2 else { continue }

            let key = kv[0].trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            let valueStr = kv[1].trimmingCharacters(in: .whitespacesAndNewlines)

            if key == "keycode" {
                keyCode = UInt16(valueStr)
            } else if key == "modifiers" || key == "mods" {
                modifiers = UInt64(valueStr)
            }
        }

        guard let keyCode, let modifiers else { return nil }
        return ParsedKeyCommand(keyCode: keyCode, modifiers: modifiers)
    }
}

