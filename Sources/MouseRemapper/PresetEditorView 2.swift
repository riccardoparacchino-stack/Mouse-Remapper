import SwiftUI

struct PresetEditorView: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Preset Editor")
                    .font(.title2).bold()
                Spacer()
                if let id = state.lastUsedPresetId,
                   let preset = state.presets.first(where: { $0.id == id }) {
                    Text(preset.name)
                        .font(.headline)
                        .foregroundStyle(.secondary)
                } else {
                    Text("New Preset")
                        .font(.headline)
                        .foregroundStyle(.secondary)
                }
            }

            Divider()

            // Placeholder editor content. Replace with your real editor UI.
            GroupBox("Mappings") {
                if state.mappings.isEmpty {
                    Text("No mappings yet. Add actions and triggers in your editor UI.")
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    List {
                        ForEach(Array(state.mappings.enumerated()), id: \.offset) { idx, mapping in
                            HStack {
                                Text("Mapping #\(idx + 1)")
                                Spacer()
                                Text("\(String(describing: mapping.trigger)) → \(String(describing: mapping.action))")
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .listStyle(.inset)
                    .frame(minHeight: 200)
                }
            }

            Spacer()

            HStack {
                Toggle("Enable Remapping", isOn: $state.remappingEnabled)
                Spacer()
                Button("Close") {
                    NSApp.keyWindow?.close()
                }
                .keyboardShortcut(.cancelAction)
            }
        }
        .padding()
    }
}

#Preview {
    PresetEditorView()
        .environmentObject(AppState())
}
