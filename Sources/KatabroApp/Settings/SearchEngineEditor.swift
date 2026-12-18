import SwiftUI

struct SearchEngineDraft: Identifiable {
    let id = UUID()
    var engine: SearchEngine?
}

struct SearchEngineEditor: View {
    let settings: SearchSettings
    let draft: SearchEngineDraft
    @Environment(\.dismiss)
    private var dismiss
    @State private var name: String
    @State private var template: String
    @State private var saveError: String?

    init(settings: SearchSettings, draft: SearchEngineDraft) {
        self.settings = settings
        self.draft = draft
        _name = State(initialValue: draft.engine?.name ?? "")
        _template = State(initialValue: draft.engine?.urlTemplate ?? "")
    }

    private var validationError: String? {
        do {
            try settings.validateDraft(id: draft.engine?.id, name: name, template: template)
            return nil
        } catch { return error.localizedDescription }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(draft.engine == nil ? "Add Search Engine" : "Edit Search Engine").font(.headline)
            Form {
                TextField("Name", text: $name)
                    .accessibilityIdentifier(AccessibilityIdentifier.settingsSearchEditorName)
                TextField("Search URL template", text: $template, axis: .vertical)
                    .lineLimit(2 ... 4)
                    .accessibilityIdentifier(AccessibilityIdentifier.settingsSearchEditorTemplate)
            }
            Text(
                """
                Use exactly one %s inside a query parameter value. GET query templates \
                only; path and POST searches are not supported.
                """
            )
            .font(.caption).foregroundStyle(.secondary)
            Text("Example: https://en.wikipedia.org/w/index.php?search=%s")
                .font(.caption).textSelection(.enabled)
            Text(
                """
                HTTP engines send queries without encryption. Search URL parameters may \
                appear in browser history, including Startpage searches.
                """
            )
            .font(.caption).foregroundStyle(.secondary)
            if let error = saveError ?? validationError {
                Text(error).foregroundStyle(.red)
                    .accessibilityIdentifier(AccessibilityIdentifier.settingsSearchEditorError)
            }
            HStack {
                Spacer()
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Save", action: save).keyboardShortcut(.defaultAction)
                    .disabled(validationError != nil)
            }
        }
        .padding(20)
        .frame(width: 520)
    }

    private func save() {
        do {
            if let engine = draft.engine {
                try settings.edit(id: engine.id, name: name, template: template)
            } else {
                try settings.add(name: name, template: template)
            }
            dismiss()
        } catch { saveError = error.localizedDescription }
    }
}
