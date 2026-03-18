import SwiftUI
import AppKit

/// A tiny `NSViewRepresentable` that captures the next keyDown event while `isRecording` is true.
///
/// This is a pragmatic SwiftUI-only MVP approach for capturing keyboard shortcuts without third-party
/// dependencies.
struct ShortcutRecorder: NSViewRepresentable {
    @Binding var isRecording: Bool
    let onShortcutCaptured: (UInt16, CGEventFlags) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onShortcutCaptured: onShortcutCaptured)
    }

    func makeNSView(context: Context) -> RecorderView {
        let view = RecorderView()
        view.coordinator = context.coordinator
        return view
    }

    func updateNSView(_ nsView: RecorderView, context: Context) {
        context.coordinator.onShortcutCaptured = onShortcutCaptured
        context.coordinator.isRecording = isRecording

        // Ensure we become first responder while recording so key events arrive here.
        guard let window = nsView.window else { return }

        if isRecording {
            if window.firstResponder !== nsView {
                window.makeFirstResponder(nsView)
            }
        } else {
            if window.firstResponder === nsView {
                window.makeFirstResponder(nil)
            }
        }
    }

    final class Coordinator: NSObject {
        var isRecording: Bool = false
        var onShortcutCaptured: (UInt16, CGEventFlags) -> Void

        init(onShortcutCaptured: @escaping (UInt16, CGEventFlags) -> Void) {
            self.onShortcutCaptured = onShortcutCaptured
        }
    }

    final class RecorderView: NSView {
        weak var coordinator: Coordinator?

        override var acceptsFirstResponder: Bool { true }

        override func keyDown(with event: NSEvent) {
            guard let coordinator else {
                super.keyDown(with: event)
                return
            }

            guard coordinator.isRecording else {
                super.keyDown(with: event)
                return
            }

            let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            let keyCode = UInt16(event.keyCode)
            let cgFlags = CGEventFlags(rawValue: UInt64(flags.rawValue))

            coordinator.onShortcutCaptured(keyCode, cgFlags)
        }
    }
}

