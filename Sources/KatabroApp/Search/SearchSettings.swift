import Foundation
import Observation

@MainActor
@Observable
final class SearchSettings {
    static let storageKey = "selectedTextSearch.settings.v1"
    static let defaultEngineID = "builtin.duckduckgo"

    private struct Snapshot: Codable {
        var version = 1
        var selectedEngineID: String
        var customEngines: [SearchEngine]
    }

    private let defaults: UserDefaults
    private(set) var selectedEngineID = defaultEngineID
    private(set) var customEngines: [SearchEngine] = []
    private(set) var recoveryError: String?

    var engines: [SearchEngine] {
        SearchEngine.builtIns + customEngines
    }

    var selectedEngine: SearchEngine? {
        guard recoveryError == nil else { return nil }
        return engines.first { $0.id == selectedEngineID }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        guard let stored = defaults.object(forKey: Self.storageKey) else { return }
        do {
            guard let data = stored as? Data else { throw SettingsError.invalidSnapshot }
            let snapshot = try JSONDecoder().decode(Snapshot.self, from: data)
            guard snapshot.version == 1 else { throw SettingsError.invalidSnapshot }
            try Self.validate(snapshot.customEngines)
            selectedEngineID = snapshot.selectedEngineID
            customEngines = snapshot.customEngines
        } catch {
            recoveryError = "Search settings could not be read. Reset them to restore searching."
        }
    }

    enum SettingsError: Error, LocalizedError {
        case invalidSnapshot
        case duplicateName
        case unavailable

        var errorDescription: String? {
            switch self {
            case .invalidSnapshot: "Search settings are invalid."
            case .duplicateName: "Choose a unique search engine name."
            case .unavailable: "Choose a valid search engine in Search Settings."
            }
        }
    }

    func select(_ id: String) throws {
        guard engines.contains(where: { $0.id == id }) else { throw SettingsError.unavailable }
        try save(selected: id, custom: customEngines)
    }

    func validateDraft(id: String?, name: String, template: String) throws {
        let engine = SearchEngine(
            id: id ?? "custom.00000000-0000-0000-0000-000000000000",
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            urlTemplate: template
        )
        try Self.validate(customEngines.filter { $0.id != id } + [engine])
    }

    func add(name: String, template: String) throws {
        let engine = SearchEngine(
            id: "custom.\(UUID().uuidString)",
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            urlTemplate: template
        )
        try save(selected: selectedEngineID, custom: customEngines + [engine])
    }

    func edit(id: String, name: String, template: String) throws {
        guard let index = customEngines.firstIndex(where: { $0.id == id }) else { throw SettingsError.unavailable }
        var updated = customEngines
        updated[index] = SearchEngine(
            id: id,
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            urlTemplate: template
        )
        try save(selected: selectedEngineID, custom: updated)
    }

    /// The caller confirms removal of the active engine before invoking this operation.
    func remove(id: String) throws {
        guard customEngines.contains(where: { $0.id == id }) else { throw SettingsError.unavailable }
        try save(
            selected: selectedEngineID == id ? Self.defaultEngineID : selectedEngineID,
            custom: customEngines.filter { $0.id != id }
        )
    }

    /// The caller confirms that resetting removes all custom engines.
    func reset() throws {
        try persist(selected: Self.defaultEngineID, custom: [])
        recoveryError = nil
    }

    private func save(selected: String, custom: [SearchEngine]) throws {
        guard recoveryError == nil else { throw SettingsError.invalidSnapshot }
        try persist(selected: selected, custom: custom)
    }

    private func persist(selected: String, custom: [SearchEngine]) throws {
        try Self.validate(custom)
        let data = try JSONEncoder().encode(Snapshot(selectedEngineID: selected, customEngines: custom))
        defaults.set(data, forKey: Self.storageKey)
        selectedEngineID = selected
        customEngines = custom
    }

    private static func validate(_ custom: [SearchEngine]) throws {
        var ids = Set<String>()
        var names = Set(SearchEngine.builtIns.map { $0.name.lowercased() })
        for engine in custom {
            try engine.validate()
            guard
                engine.id.hasPrefix("custom."),
                UUID(uuidString: String(engine.id.dropFirst(7))) != nil,
                ids.insert(engine.id).inserted
            else { throw SettingsError.invalidSnapshot }
            guard names.insert(engine.name.lowercased()).inserted else { throw SettingsError.duplicateName }
        }
    }
}
