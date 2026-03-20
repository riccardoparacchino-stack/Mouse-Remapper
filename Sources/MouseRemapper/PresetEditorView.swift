import SwiftUI
import ApplicationServices

extension Notification.Name {
    static let mouseRemapperOpenPresetInEditor = Notification.Name("MouseRemapper.OpenPresetInEditor")
}

struct PresetEditorView: View {
    @EnvironmentObject private var state: AppState

    private let presetStore = PresetStore()

    @State private var isRecordingShortcut = false
    @State private var selectedPresetId: UUID?
    @State private var newPresetName: String = ""
    @State private var renamePresetName: String = ""

    let initialPreset: Preset?

    init(initialPreset: Preset?) {
        self.initialPreset = initialPreset
    }

    var body: some View {
        VStack(spacing: 16) {
            listeningBar

            if !state.accessibilityTrusted {
                permissionSection
            } else {
                presetSection
            }

            detectedButtonSection
        }
        .padding(24)
        .onAppear(perform: setupInitialState)
        .onReceive(NotificationCenter.default.publisher(for: .mouseRemapperOpenPresetInEditor)) { notification in
            if let preset = notification.object as? Preset {
                applyPresetForEditing(preset)
            }
        }
    }

    private var permissionSection: some View {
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

                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                    state.accessibilityTrusted = AXIsProcessTrusted()
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var listeningBar: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(style: StrokeStyle(lineWidth: 1, dash: [4]))
                .foregroundStyle(state.isListeningForButton ? Color.accentColor : Color.secondary.opacity(0.4))
                .background(
                    (state.isListeningForButton ? Color.accentColor.opacity(0.08) : Color.clear)
                        .cornerRadius(8)
                )

            VStack(spacing: 4) {
                Text("Hover here and click an extra mouse button to select it for mapping.")
                    .font(.subheadline)
                if state.isListeningForButton {
                    Text("Listening for mouse button...")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
        }
        .frame(height: 56)
        .onHover { isHovering in
            state.isListeningForButton = isHovering
        }
    }

    @ViewBuilder
    private var presetSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Presets")
                .font(.headline)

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

                HStack {
                    Button("Load Selected Preset") {
                        guard
                            let id = selectedPresetId,
                            let preset = state.presets.first(where: { $0.id == id })
                        else { return }

                        applyPresetForEditing(preset)
                        state.lastUsedPresetId = preset.id
                        presetStore.setLastUsedPresetId(preset.id)
                    }
                    .disabled(selectedPresetId == nil)

                    Spacer()

                    Button("Save Changes") {
                        guard
                            let id = selectedPresetId,
                            var preset = state.presets.first(where: { $0.id == id })
                        else { return }

                        preset.mappings = state.mappings
                        presetStore.upsertPreset(preset)
                        state.presets = presetStore.loadPresets()
                    }
                    .disabled(selectedPresetId == nil)
                }
            }

            HStack(spacing: 8) {
                TextField("New preset name", text: $newPresetName)
                    .textFieldStyle(.roundedBorder)

                Button("Save New Preset") {
                    let name = newPresetName.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !name.isEmpty else { return }

                    let preset = Preset(name: name, mappings: state.mappings)
                    presetStore.upsertPreset(preset)
                    state.presets = presetStore.loadPresets()
                    selectedPresetId = preset.id
                    state.lastUsedPresetId = preset.id
                    presetStore.setLastUsedPresetId(preset.id)
                    newPresetName = ""
                }
                .disabled(state.mappings.isEmpty)
            }

            if let id = selectedPresetId,
               let preset = state.presets.first(where: { $0.id == id }) {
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

    @ViewBuilder
    private var detectedButtonSection: some View {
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

    private func setupInitialState() {
        if state.presets.isEmpty {
            state.presets = presetStore.loadPresets()
        }

        if let preset = initialPreset {
            applyPresetForEditing(preset)
            selectedPresetId = preset.id
        } else if selectedPresetId == nil {
            selectedPresetId = state.lastUsedPresetId ?? state.presets.first?.id
        }

        if let id = selectedPresetId,
           let preset = state.presets.first(where: { $0.id == id }) {
            applyPresetForEditing(preset)
        }

        if let id = selectedPresetId,
           let preset = state.presets.first(where: { $0.id == id }) {
            renamePresetName = preset.name
        }
    }

    private func applyPresetForEditing(_ preset: Preset) {
        state.mappings = preset.mappings
    }

    private func applyAction(_ action: String?, for mouseButton: Int) {
        if let idx = state.mappings.firstIndex(where: { $0.mouseButton == mouseButton }) {
            state.mappings[idx] = ButtonMapping(mouseButton: mouseButton, action: action)
        } else {
            state.mappings.append(ButtonMapping(mouseButton: mouseButton, action: action))
        }
    }
}

