import Foundation

/// A named set of button mappings that can be switched between.
struct Preset: Codable, Hashable, Identifiable {
    var id: UUID
    var name: String
    var mappings: [ButtonMapping]

    init(id: UUID = UUID(), name: String, mappings: [ButtonMapping] = []) {
        self.id = id
        self.name = name
        self.mappings = mappings
    }
}

