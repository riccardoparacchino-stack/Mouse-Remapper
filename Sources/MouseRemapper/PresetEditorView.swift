import SwiftUI
import ApplicationServices

/// Full editor window content: enable remapping, permission prompt, mapping UI, and preset save/rename.
struct PresetEditorView: View {
    @EnvironmentObject private var state: AppState

    private let presetStore = PresetStore()

    @State private var isRecordingShortcut = false
    @State private var editorPresetName: String = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Toggle("Enable Remapping", isOn: $state.remappingEnabled)
                    .toggleStyle(.switch)
                Spacer()
                if !state.accessibilityTrusted {
                    Button("Request Accessibility Permission") {
                        requestAccessibility()
                    }
                }
            }

            if !state.accessibilityTrusted {
                Text("Accessibility permission required to intercept input.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Divider()

            mappingSection

            Divider()

            presetSection
        }
        .padding(20)
        .frame(minWidth: 520, minHeight: 420)
        .onAppear {
            // Initialize editor preset name from last used preset if available.
            if let id = state.lastUsedPresetId,
               let preset = state.presets.first(where: { $0.id == id }) {
                editorPresetName = preset.name
            }
        }
    }

    @ViewBuilder
    private var mappingSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Remap Extra Mouse Buttons")
                .font(.title3)

            if let button = state.lastDetectedButton, button >= 3 {
                let currentMapping = state.mappings.first(where: { $0.mouseButton == button })
                let currentAction = currentMapping?.action

                VStack(alignment: .leading, spacing: 8) {
                    Text("Detected button: \(button)")
                        .font(.headline)

                    Text("Assigned action:")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    if let currentAction {
                        Text(currentAction)
                            .textSelection(.enabled)
                    } else {
                        Text("(none)")
                            .foregroundStyle(.secondary)
                    }

                    HStack(spacing: 8) {
                        Button(isRecordingShortcut ? "Press keys..." : "Record Shortcut") {
                            isRecordingShortcut = true
                        }
                        .keyboardShortcut(nil)

                        if isRecordingShortcut {
                            Button("Cancel") { isRecordingShortcut = false }
                        }

                        Button("Clear Mapping") {
                            applyAction(nil, for: button)
                        }
                        .disabled(currentAction == nil)
                    }

                    ShortcutRecorder(isRecording: $isRecordingShortcut) { keyCode, modifiers in
                        let action = "keyCode=\(keyCode);modifiers=\(modifiers.rawValue)"
                        applyAction(action, for: button)
                        isRecordingShortcut = false
                    }
                    .frame(width: 1, height: 1)
                    .opacity(0.01)
                }
            } else if let button = state.lastDetectedButton {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Detected button: \(button)")
                    Text("Only extra buttons (3+) can be mapped in this MVP.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            } else {
                Text("Press an extra mouse button (3+) to map it.")
                    .foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder
    private var presetSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Preset")
                .font(.title3)

            TextField("Preset name", text: $editorPresetName)
                .textFieldStyle(.roundedBorder)

            HStack {
                Button("Save Changes") {
                    saveChanges()
                }
                .buttonStyle(.borderedProminent)
                .disabled(editorPresetName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                Button("New Preset") {
                    createNewPreset()
                }
            }
        }
    }

    private func applyAction(_ action: String?, for mouseButton: Int) {
        if let idx = state.mappings.firstIndex(where: { $0.mouseButton == mouseButton }) {
            state.mappings[idx] = ButtonMapping(mouseButton: mouseButton, action: action)
        } else {
            state.mappings.append(ButtonMapping(mouseButton: mouseButton, action: action))
        }
    }

    private func requestAccessibility() {
        let options: CFDictionary = [
            kAXTrustedCheckOptionPrompt.takeRetainedValue() as String: true
        ] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
            state.accessibilityTrusted = AXIsProcessTrusted()
        }
    }

    private func saveChanges() {
        let name = editorPresetName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }

        // If a preset with lastUsedPresetId exists, update it; otherwise, create a new one.
        if let id = state.lastUsedPresetId, let existing = state.presets.first(where: { $0.id == id }) {
            var updated = existing
            updated.name = name
            updated.mappings = state.mappings
            presetStore.upsertPreset(updated)
            state.presets = presetStore.loadPresets()
        } else {
            let preset = Preset(name: name, mappings: state.mappings)
            presetStore.upsertPreset(preset)
            state.presets = presetStore.loadPresets()
            state.lastUsedPresetId = preset.id
        }
    }

    private func createNewPreset() {
        let name = editorPresetName.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalName = name.isEmpty ? "Untitled" : name
        let preset = Preset(name: finalName, mappings: state.mappings)
        presetStore.upsertPreset(preset)
        state.presets = presetStore.loadPresets()
        state.lastUsedPresetId = preset.id
        editorPresetName = preset.name
    }
}

#if DEBUG
#Preview {
    PresetEditorView()
        .environmentObject(AppState())
        .frame(width: 600, height: 480)
}
#endif
