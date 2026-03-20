import Foundation
import Combine

/// Shared state between the background input logic and the UI.
final class AppState: ObservableObject {
    /// Most recent mouse button detected by `EventManager` (Step 2).
    @Published var lastDetectedButton: Int?

    /// Current button-to-action mappings.
    ///
    /// In later steps this will come from `PresetStore` (Step 7) and be switchable (Step 10).
    @Published var mappings: [ButtonMapping] = []

    /// Presets available in the UI (loaded from `PresetStore` in later steps).
    @Published var presets: [Preset] = []

    /// The id of the currently selected/last-used preset.
    @Published var lastUsedPresetId: UUID?

    /// Accessibility permission status required for `CGEventTap` input interception.
    @Published var accessibilityTrusted: Bool = false

    /// Whether the pointer is currently hovering the listening area in the editor.
    ///
    /// When `true`, `MappingEngine` is allowed to suppress mouse events and
    /// fire mapped shortcuts for the detected button.
    @Published var isListeningForButton: Bool = false

    init(lastDetectedButton: Int? = nil) {
        self.lastDetectedButton = lastDetectedButton
    }
}

