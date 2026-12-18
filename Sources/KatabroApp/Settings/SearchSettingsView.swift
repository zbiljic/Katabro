import SwiftUI

struct SearchSettingsView: View {
    let settings: SearchSettings
    let clipboardShortcutSettings: GlobalShortcutSettings
    let openServiceShortcutSettings: () -> Bool
    @State private var showingManager = false
    @State private var confirmingReset = false
    @State private var errorMessage: String?
    @State private var showingShortcutSettingsError = false

    var body: some View {
        Form {
            Section {
                if let recoveryError = settings.recoveryError {
                    Text(recoveryError).foregroundStyle(.red)
                    Button("Reset Search Settings…") { confirmingReset = true }
                } else {
                    Picker("Search engine", selection: Binding(
                        get: { settings.selectedEngineID },
                        set: { id in perform { try settings.select(id) } }
                    )) {
                        if settings.selectedEngine == nil {
                            Text("Choose an engine").tag(settings.selectedEngineID)
                        }
                        Section("Built-in") {
                            ForEach(SearchEngine.builtIns) { engine in Text(engine.name).tag(engine.id) }
                        }
                        Section("Custom") {
                            ForEach(settings.customEngines) { engine in Text(engine.name).tag(engine.id) }
                        }
                    }
                    .accessibilityIdentifier(AccessibilityIdentifier.settingsSearchEngine)
                    if let engine = settings.selectedEngine {
                        Text(engine.urlTemplate.replacingOccurrences(of: "%s", with: "search").urlHost)
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Button("Manage Search Engines…") { showingManager = true }
                        .accessibilityIdentifier(AccessibilityIdentifier.settingsSearchManage)
                }
                if let errorMessage {
                    Text(errorMessage).foregroundStyle(.red)
                }
            } header: {
                Text("Search Engine")
            } footer: {
                Text("Queries are limited to 2,000 UTF-8 bytes. Kagi and You.com may require browser sign-in.")
            }
            Section("Selected Text") {
                Text("Select text in another app, choose Services → Search with Katabro, then choose a browser.")
                Text("Assign a shortcut in System Settings → Keyboard → Keyboard Shortcuts → Services → Searching.")
                Button("Configure Selected Text Shortcut…") {
                    showingShortcutSettingsError = !openServiceShortcutSettings()
                }
                .accessibilityIdentifier(AccessibilityIdentifier.settingsSearchServiceShortcut)
                Text(
                    """
                    Uses the engine selected here in your chosen browser, independently of \
                    that browser’s default engine.
                    """
                )
                Text(
                    """
                    Services requires an app that exposes selected text. It does not work in \
                    every app or secure field.
                    """
                )
                .foregroundStyle(.secondary)
            }
            Section("Search Clipboard") {
                GlobalShortcutSettingsRow(
                    settings: clipboardShortcutSettings,
                    toggleAccessibilityIdentifier: AccessibilityIdentifier.settingsSearchClipboardShortcutToggle,
                    fieldAccessibilityIdentifier: AccessibilityIdentifier.settingsSearchClipboardShortcutField,
                    statusAccessibilityIdentifier: AccessibilityIdentifier.settingsSearchClipboardShortcutStatus,
                    accessibilityHelp: "Click, then press the global Search Clipboard shortcut. "
                        + "Use at least two modifier keys. Press Escape to cancel."
                )
                Text("Searches copied text with the selected engine, then lets you choose a browser.")
                Text("Reads the clipboard only when invoked and leaves its contents unchanged.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("Privacy") {
                privacyRow(
                    "Searches always ask for a browser first, then send the text to the provider.",
                    systemImage: "paperplane"
                )
                privacyRow(
                    "Searches aren’t saved or synced. Engine settings stay on this Mac.",
                    systemImage: "lock"
                )
                privacyRow(
                    "Browser history follows each browser’s own settings.",
                    systemImage: "clock.arrow.circlepath"
                )
            }
        }
        .formStyle(.grouped)
        .accessibilityIdentifier(AccessibilityIdentifier.settingsSearchForm)
        .sheet(isPresented: $showingManager) { SearchEngineManager(settings: settings) }
        .alert("Couldn’t Open Keyboard Settings", isPresented: $showingShortcutSettingsError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Open System Settings → Keyboard → Keyboard Shortcuts → Services → Searching.")
        }
        .alert("Reset Search Settings?", isPresented: $confirmingReset) {
            Button("Reset", role: .destructive) { perform { try settings.reset() } }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This removes all custom engines and restores DuckDuckGo for future searches.")
        }
    }

    private func privacyRow(_ text: String, systemImage: String) -> some View {
        Label {
            Text(text)
        } icon: {
            Image(systemName: systemImage)
                .foregroundStyle(.secondary)
                .frame(width: 16)
                .accessibilityHidden(true)
        }
    }

    private func perform(_ action: () throws -> Void) {
        do { try action(); errorMessage = nil } catch { errorMessage = error.localizedDescription }
    }
}

private extension String {
    var urlHost: String {
        URLComponents(string: self)?.host ?? self
    }
}

private struct SearchEngineManager: View {
    let settings: SearchSettings
    @Environment(\.dismiss)
    private var dismiss
    @State private var selection: String?
    @State private var editor: SearchEngineDraft?
    @State private var removing: SearchEngine?
    @State private var errorMessage: String?

    private var selectedCustom: SearchEngine? {
        settings.customEngines.first { $0.id == selection }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Search Engines").font(.headline)
            List(selection: $selection) {
                Section("Built-in") {
                    ForEach(SearchEngine.builtIns) { engine in row(engine).tag(engine.id) }
                }
                Section("Custom") {
                    ForEach(settings.customEngines) { engine in row(engine).tag(engine.id) }
                }
            }
            .accessibilityIdentifier(AccessibilityIdentifier.settingsSearchEngineList)
            HStack {
                Button("Add…") { editor = SearchEngineDraft() }
                    .accessibilityIdentifier(AccessibilityIdentifier.settingsSearchAdd)
                Button("Edit…") {
                    if let selectedCustom {
                        editor = SearchEngineDraft(engine: selectedCustom)
                    }
                }
                .disabled(selectedCustom == nil)
                .accessibilityIdentifier(AccessibilityIdentifier.settingsSearchEdit)
                Button("Remove…") { removing = selectedCustom }
                    .disabled(selectedCustom == nil)
                    .accessibilityIdentifier(AccessibilityIdentifier.settingsSearchRemove)
                Spacer()
                Button("Done") { dismiss() }.keyboardShortcut(.cancelAction)
            }
            if let errorMessage {
                Text(errorMessage).foregroundStyle(.red)
            }
        }
        .padding(20)
        .frame(width: 540, height: 480)
        .sheet(item: $editor) { draft in SearchEngineEditor(settings: settings, draft: draft) }
        .alert("Remove Search Engine?", isPresented: Binding(
            get: { removing != nil }, set: {
                if !$0 {
                    removing = nil
                }
            }
        )) {
            Button("Remove", role: .destructive) {
                guard let removing else { return }
                do {
                    try settings.remove(id: removing.id)
                    selection = nil
                } catch { errorMessage = error.localizedDescription }
                self.removing = nil
            }
            Button("Cancel", role: .cancel) { removing = nil }
        } message: {
            Text(
                removing?.id == settings.selectedEngineID
                    ? "Future searches will switch to DuckDuckGo. Accepted queued searches keep their destination."
                    : "This removes the custom engine. Accepted queued searches keep their destination."
            )
        }
    }

    private func row(_ engine: SearchEngine) -> some View {
        HStack {
            Text(engine.name)
            Spacer()
            if engine.id == settings.selectedEngineID {
                Text("Active").foregroundStyle(.secondary)
            }
        }
        .contentShape(Rectangle())
        .accessibilityIdentifier("settings.search.row.\(engine.id)")
    }
}
