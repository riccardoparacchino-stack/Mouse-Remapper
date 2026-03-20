import Foundation

/// Persists presets in `UserDefaults`.
///
/// MVP behavior:
/// - Store/retrieve an array of `Preset`s.
/// - Store the id of the last-used preset for Step 10/12.
final class PresetStore {
    private let defaults: UserDefaults

    private let presetsKey = "MouseRemapper.presets"
    private let lastUsedPresetIdKey = "MouseRemapper.lastUsedPresetId"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func loadPresets() -> [Preset] {
        guard let data = defaults.data(forKey: presetsKey) else { return [] }
        do {
            return try JSONDecoder().decode([Preset].self, from: data)
        } catch {
            return []
        }
    }

    func savePresets(_ presets: [Preset]) {
        do {
            let data = try JSONEncoder().encode(presets)
            defaults.set(data, forKey: presetsKey)
        } catch {
            // MVP: ignore write errors for now.
        }
    }

    func loadLastUsedPresetId() -> UUID? {
        defaults.string(forKey: lastUsedPresetIdKey).flatMap(UUID.init(uuidString:))
    }

    func setLastUsedPresetId(_ id: UUID?) {
        if let id {
            defaults.set(id.uuidString, forKey: lastUsedPresetIdKey)
        } else {
            defaults.removeObject(forKey: lastUsedPresetIdKey)
        }
    }

    /// Upserts a preset by `preset.id`.
    func upsertPreset(_ preset: Preset) {
        var presets = loadPresets()
        if let idx = presets.firstIndex(where: { $0.id == preset.id }) {
            presets[idx] = preset
        } else {
            presets.append(preset)
        }
        savePresets(presets)
    }

    /// Renames a preset; no-op if not found.
    func renamePreset(id: UUID, newName: String) {
        var presets = loadPresets()
        guard let idx = presets.firstIndex(where: { $0.id == id }) else { return }
        presets[idx].name = newName
        savePresets(presets)
    }

    /// Fetches a preset by id.
    func loadPreset(id: UUID) -> Preset? {
        loadPresets().first(where: { $0.id == id })
    }
}

