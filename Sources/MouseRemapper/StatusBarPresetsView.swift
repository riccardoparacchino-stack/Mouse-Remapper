import SwiftUI

struct StatusBarPresetsView: View {
    @EnvironmentObject private var state: AppState

    let onEditPreset: (Preset) -> Void
    let onCreatePreset: () -> Void

    @State private var selectedPresetId: UUID?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Presets")
                .font(.headline)

            if state.presets.isEmpty {
                Text("No presets yet.\nOpen the editor to create one.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } else {
                List(selection: $selectedPresetId) {
                    ForEach(state.presets) { preset in
                        Text(preset.name)
                            .tag(Optional(preset.id))
                    }
                }
                .frame(height: 160)
            }

            HStack {
                Button("Edit Selected") {
                    guard
                        let id = selectedPresetId,
                        let preset = state.presets.first(where: { $0.id == id })
                    else { return }
                    onEditPreset(preset)
                }
                .disabled(selectedPresetId == nil)

                Spacer()

                Button("New Preset") {
                    onCreatePreset()
                }
            }
        }
        .padding(16)
        .frame(minWidth: 320)
        .onAppear {
            if selectedPresetId == nil {
                selectedPresetId = state.lastUsedPresetId ?? state.presets.first?.id
            }
        }
    }
}

