import SwiftUI
import ApplicationServices

struct ContentView: View {
    @EnvironmentObject private var state: AppState
    @State private var isRecordingShortcut = false

    private let presetStore = PresetStore()

    @State private var selectedPresetId: UUID?
    @State private var newPresetName: String = ""
    @State private var renamePresetName: String = ""

    var body: some View {
        VStack(spacing: 12) {
            Text("Mouse Remapper MVP")
                .font(.headline)

            if !state.accessibilityTrusted {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Accessibility permission required")
                        .font(.title3)
                    Text("To remap mouse buttons globally, the app needs Accessibility permission to monitor input.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)

                    Button("Request Accessibility Permission") {
                        let options: CFDictionary = [
                            kAXTrustedCheckOptionPrompt.takeRetainedValue() as String: true
                        ] as CFDictionary
                        _ = AXIsProcessTrustedWithOptions(options)

                        // Permission changes aren't always instantaneous; re-check shortly.
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                            state.accessibilityTrusted = AXIsProcessTrusted()
                        }
                    }
                }
            } else {
                presetSection
            }

            if let button = state.lastDetectedButton, button >= 3 {
                let currentMapping = state.mappings.first(where: { $0.mouseButton == button })
                let currentAction = currentMapping?.action

                VStack(alignment: .leading, spacing: 8) {
                    Text("Detected button: \(button)")
                        .font(.title3)

                    Text("Assigned action:")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    if let currentAction {
                        Text(currentAction)
                            .font(.body)
                            .textSelection(.enabled)
                    } else {
                        Text("(none)")
                            .foregroundStyle(.secondary)
                    }

                    Button(isRecordingShortcut ? "Press keys..." : "Record Shortcut") {
                        isRecordingShortcut = true
                    }
                    .keyboardShortcut(nil)

                    ShortcutRecorder(isRecording: $isRecordingShortcut) { keyCode, modifiers in
                        let action = "keyCode=\(keyCode);modifiers=\(modifiers.rawValue)"
                        applyAction(action, for: button)
                        isRecordingShortcut = false
                    }
                    .frame(width: 1, height: 1)
                    .opacity(0.01)

                    if isRecordingShortcut {
                        Button("Cancel") {
                            isRecordingShortcut = false
                        }
                    }

                    Button("Clear Mapping") {
                        applyAction(nil, for: button)
                    }
                    .disabled(currentAction == nil)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else if let button = state.lastDetectedButton {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Detected button: \(button)")
                        .font(.title3)
                    Text("Only extra buttons (3+) can be mapped in this MVP.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                Text("Press an extra mouse button (3+) to map it.")
                    .foregroundStyle(.secondary)
            }
        }
        .padding(24)
        .frame(minWidth: 360, minHeight: 160)
        .onAppear {
            // MVP: load presets once so the UI can manage them.
            if state.presets.isEmpty {
                state.presets = presetStore.loadPresets()
            }
            if selectedPresetId == nil {
                selectedPresetId = state.lastUsedPresetId ?? state.presets.first?.id ?? nil
            }
            syncRenameName()
        }
        .onChange(of: selectedPresetId) { _ in
            syncRenameName()
        }
    }

    @ViewBuilder
    private var presetSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Presets")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            if state.presets.isEmpty {
                Text("No presets yet. Save one from the section below.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } else {
                Picker("Preset", selection: $selectedPresetId) {
                    ForEach(state.presets) { preset in
                        Text(preset.name).tag(Optional(preset.id))
                    }
                }
                .frame(maxWidth: .infinity)

                Button("Load Selected Preset") {
                    guard
                        let selectedPresetId,
                        let preset = state.presets.first(where: { $0.id == selectedPresetId })
                    else { return }

                    state.mappings = preset.mappings
                    state.lastUsedPresetId = preset.id
                    presetStore.setLastUsedPresetId(preset.id)
                }
                .disabled(selectedPresetId == nil)
            }

            HStack(spacing: 8) {
                TextField("New preset name", text: $newPresetName)
                    .textFieldStyle(.roundedBorder)

                Button("Save") {
                    let name = newPresetName.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !name.isEmpty else { return }

                    let preset = Preset(name: name, mappings: state.mappings)
                    presetStore.upsertPreset(preset)
                    state.presets = presetStore.loadPresets()
                    selectedPresetId = preset.id
                    newPresetName = ""
                }
                .disabled(state.mappings.isEmpty)
            }

            if let selectedPresetId,
               let preset = state.presets.first(where: { $0.id == selectedPresetId }) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Rename Selected")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    TextField("Preset name", text: $renamePresetName)
                        .textFieldStyle(.roundedBorder)
                    Button("Apply Rename") {
                        let newName = renamePresetName.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !newName.isEmpty else { return }
                        presetStore.renamePreset(id: preset.id, newName: newName)
                        state.presets = presetStore.loadPresets()
                        renamePresetName = newName
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
        }
    }

    private func syncRenameName() {
        guard let selectedPresetId else {
            renamePresetName = ""
            return
        }
        renamePresetName = state.presets.first(where: { $0.id == selectedPresetId })?.name ?? ""
    }

    private func applyAction(_ action: String?, for mouseButton: Int) {
        if let idx = state.mappings.firstIndex(where: { $0.mouseButton == mouseButton }) {
            state.mappings[idx] = ButtonMapping(mouseButton: mouseButton, action: action)
        } else {
            state.mappings.append(ButtonMapping(mouseButton: mouseButton, action: action))
        }
    }
}

#if DEBUG
struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        ContentView()
            .environmentObject(AppState())
    }
}
#endif

