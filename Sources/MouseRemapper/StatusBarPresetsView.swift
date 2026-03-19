import SwiftUI

/// Lightweight popover view showing presets and actions to edit or create a new preset.
struct StatusBarPresetsView: View {
    @EnvironmentObject private var state: AppState

    /// Called when the user taps Edit. Passes the currently selected preset id (if any).
    var onEditSelected: (UUID?) -> Void
    /// Called when the user taps New Preset.
    var onNewPreset: () -> Void

    private let presetStore = PresetStore()
    @State private var selectedPresetId: UUID?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Presets")
                .font(.headline)

            if state.presets.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("No presets yet")
                        .foregroundStyle(.secondary)
                    Button("New Preset") {
                        onNewPreset()
                    }
                }
            } else {
                // Simple list with single selection.
                List(selection: $selectedPresetId) {
                    ForEach(state.presets) { preset in
                        Text(preset.name)
                            .tag(Optional(preset.id))
                    }
                }
                .frame(minHeight: 180)

                HStack {
                    Button("Edit Selected") {
                        onEditSelected(selectedPresetId)
                    }
                    .disabled(selectedPresetId == nil)

                    Spacer()

                    Button("New Preset") {
                        onNewPreset()
                    }
                }
            }
        }
        .padding(16)
        .frame(minWidth: 320, minHeight: 240)
        .onAppear {
            // Ensure presets are loaded and initialize selection.
            if state.presets.isEmpty {
                state.presets = presetStore.loadPresets()
            }
            if selectedPresetId == nil {
                selectedPresetId = state.lastUsedPresetId ?? state.presets.first?.id
            }
            applySelection()
        }
        .onChange(of: selectedPresetId) { _ in
            applySelection()
        }
    }

    private func applySelection() {
        guard let id = selectedPresetId, let preset = state.presets.first(where: { $0.id == id }) else { return }
        state.mappings = preset.mappings
        state.lastUsedPresetId = id
        presetStore.setLastUsedPresetId(id)
    }
}

#if DEBUG
#Preview {
    StatusBarPresetsView(onEditSelected: { _ in }, onNewPreset: {})
        .environmentObject(AppState())
        .frame(width: 360, height: 280)
}
#endif
