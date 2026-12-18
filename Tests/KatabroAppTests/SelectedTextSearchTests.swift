import AppKit
@testable import Katabro
import KatabroCore
import Testing

@MainActor
@Suite("Selected text search")
struct SelectedTextSearchTests {
    private func settings() throws -> SearchSettings {
        let defaults = try #require(UserDefaults(suiteName: "SearchTests.\(UUID().uuidString)"))
        return SearchSettings(defaults: defaults)
    }

    @Test("built-in catalog and exact query encoding", arguments: SearchEngine.builtIns)
    func builtIns(engine: SearchEngine) throws {
        #expect(SearchEngine.builtIns.count == 13)
        try engine.validate()
        let query = "C++ a+b %2B a&b=c#d \"🦊\" https://example.com"
        let destination = try engine.destination(for: " \n" + query + "\t ")
        let components = try #require(URLComponents(url: destination.url, resolvingAgainstBaseURL: false))
        let key = switch engine.id {
        case "builtin.baidu": "wd"
        case "builtin.yahoo": "p"
        case "builtin.yandex": "text"
        case "builtin.startpage": "query"
        default: "q"
        }
        let rawQuery = try #require(components.percentEncodedQuery)
        let pair = try #require(rawQuery.split(separator: "&").first { $0.hasPrefix(key + "=") })
        let rawValue = pair.dropFirst(key.count + 1)
        #expect(String(rawValue).replacingOccurrences(of: "+", with: " ").removingPercentEncoding == query)
        #expect(components.queryItems?.contains { $0.name == key } == true)
        if engine.id == "builtin.baidu" {
            #expect(components.queryItems?.contains { $0.name == "ie" && $0.value == "utf-8" } == true)
        }
        #expect(engine.id.hasPrefix("builtin."))
    }

    @Test("fixed query bytes retain form semantics", arguments: [
        "https://example.com/?scope=foo+bar&q=%s",
        "https://example.com/?scope=foo%2Bbar&q=%s",
        "https://example.com/?q=site%3Aexample.com+%s",
        "http://localhost:8080/search?other=fixed&term=prefix%sSuffix",
        "https://en.wikipedia.org/w/index.php?search=%s",
        "https://ja.wikipedia.org/w/index.php?title=%E7%89%B9%E5%88%A5:%E6%A4%9C%E7%B4%A2&search=%s",
    ])
    func fixedBytes(template: String) throws {
        let engine = SearchEngine(id: "test", name: "Test", urlTemplate: template)
        let url = try engine.destination(for: "C++ a+b").url.absoluteString
        #expect(url == template.replacingOccurrences(of: "%s", with: "C%2B%2B%20a%2Bb"))
        let components = try #require(URLComponents(string: url))
        let raw = try #require(components.percentEncodedQuery)
        let decoded = try #require(raw.replacingOccurrences(of: "+", with: " ").removingPercentEncoding)
        #expect(decoded.contains("C++ a+b"))
        if template.contains("foo+bar") {
            #expect(decoded.contains("scope=foo bar"))
        }
        if template.contains("foo%2Bbar") {
            #expect(decoded.contains("scope=foo+bar"))
        }
    }

    @Test("invalid templates are rejected", arguments: [
        "javascript:alert(%s)", "file:///tmp?q=%s", "katabro://host?q=%s", "/search?q=%s",
        "https://%s.example.com/?q=x", "https://example.com/%s?q=x",
        "https://example.com/?%s=x", "https://example.com/?q=x#%s",
        "https://example.com/?q=%s&b=%s", "https://example.com/?q=x",
        "https://user:pass@example.com/?q=%s", "https://example.com/?q=%s#fragment",
        "https://example.com/?q=%s&b=%ZZ", "https://example.com/?q=%s a",
        "https://user%FF:pw%FF@example.com/?q=%s", "https://example.com/?q=%s#frag%FF",
        "https://example.com:0/?q=%s", "https://example.com:99999/?q=%s",
        "https://example.com:9223372036854775808/?q=%s",
        "https://example.com/search?q=%s&filter[lang]=en", "https://example.com/?t=é&q=%s",
        "https://example.com/p%20a|b?q=%s",
    ])
    func invalidTemplates(template: String) {
        #expect(throws: (any Error).self) {
            try SearchEngine(id: "test", name: "Test", urlTemplate: template).validate()
        }
    }

    @Test("query and expanded URL size boundaries")
    func limits() throws {
        let engine = try #require(SearchEngine.builtIns.first)
        _ = try engine.destination(for: String(repeating: "a", count: 2000))
        for text in ["", " \t\n", String(repeating: "a", count: 2001), String(repeating: "🦊", count: 501)] {
            #expect(throws: (any Error).self) { try engine.destination(for: text) }
        }
        let large = SearchEngine(
            id: "test",
            name: "Test",
            urlTemplate: "https://example.com/?fixed=" + String(repeating: "a", count: 4000) +
                "&q=%s"
        )
        #expect(throws: (any Error).self) { try large.destination(for: String(repeating: "🦊", count: 500)) }
    }

    @Test("the final URL limit includes the encoded query")
    func encodedQueryLimit() throws {
        let engine = SearchEngine(
            id: "test",
            name: "Test",
            urlTemplate: "https://example.com/?fixed=" + String(repeating: "%41", count: 1300) + "&q=%s"
        )
        try engine.validate()
        _ = try engine.destination(for: "ok")
        #expect(throws: SearchEngine.ValidationError.destination) {
            try engine.destination(for: String(repeating: "é", count: 1000))
        }
    }

    @Test("names, templates and duplicate records are validated on load")
    func catalogBoundaries() throws {
        for name in ["", "   ", String(repeating: "a", count: 81)] {
            #expect(throws: (any Error).self) {
                try SearchEngine(id: "test", name: name, urlTemplate: "https://example.com/?q=%s").validate()
            }
        }
        #expect(throws: (any Error).self) {
            try SearchEngine(
                id: "test",
                name: "Test",
                urlTemplate: "https://example.com/?q=%s&fixed=" + String(repeating: "a", count: 4096)
            )
            .validate()
        }
        let defaults = try #require(UserDefaults(suiteName: "SearchTests.\(UUID().uuidString)"))
        let settings = SearchSettings(defaults: defaults)
        try settings.add(name: "Custom", template: "https://example.com/?q=%s")
        let data = try #require(defaults.data(forKey: SearchSettings.storageKey))
        var object = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let custom = try #require(object["customEngines"] as? [[String: Any]])
        object["customEngines"] = custom + custom
        let duplicate = try JSONSerialization.data(withJSONObject: object)
        defaults.set(duplicate, forKey: SearchSettings.storageKey)
        #expect(SearchSettings(defaults: defaults).recoveryError != nil)
        #expect(defaults.data(forKey: SearchSettings.storageKey) == duplicate)
        #expect(throws: (any Error).self) {
            try settings.validateDraft(id: nil, name: "CUSTOM", template: "https://example.com/?q=%s")
        }
    }

    @Test("custom CRUD validates before persistence and preserves IDs")
    func persistence() throws {
        let defaults = try #require(UserDefaults(suiteName: "SearchTests.\(UUID().uuidString)"))
        let settings = SearchSettings(defaults: defaults)
        try settings.add(name: "Local", template: "http://localhost:8080/search?term=%s")
        let id = try #require(settings.customEngines.first?.id)
        try settings.select(id)
        let accepted = try #require(settings.selectedEngine).destination(for: "old")
        try settings.edit(id: id, name: "Changed", template: "https://example.com/?q=%s")
        #expect(settings.selectedEngineID == id)
        #expect(accepted.url.host() == "localhost")
        let before = defaults.data(forKey: SearchSettings.storageKey)
        #expect(throws: (any Error).self) { try settings.add(name: "Google", template: "https://example.com/?q=%s") }
        #expect(throws: (any Error).self) { try settings.edit(id: id, name: "", template: "bad") }
        #expect(throws: (any Error).self) { try settings.remove(id: "builtin.google") }
        #expect(defaults.data(forKey: SearchSettings.storageKey) == before)
        let reload = SearchSettings(defaults: defaults)
        #expect(reload.selectedEngineID == id)
        #expect(reload.customEngines == settings.customEngines)
        try reload.remove(id: id)
        #expect(reload.selectedEngineID == SearchSettings.defaultEngineID)
        #expect(reload.customEngines.isEmpty)
    }

    @Test("corrupt and unsupported snapshots remain intact until reset", arguments: [
        Data("invalid".utf8),
        Data(#"{"version":2,"selectedEngineID":"builtin.google","customEngines":[]}"#.utf8),
        Data(
            // swiftlint:disable:next line_length
            #"{"version":1,"selectedEngineID":"builtin.google","customEngines":[{"id":"builtin.google","name":"Custom","urlTemplate":"https://example.com/?q=%s"}]}"#
                .utf8
        ),
    ])
    func recovery(data: Data) throws {
        let defaults = try #require(UserDefaults(suiteName: "SearchTests.\(UUID().uuidString)"))
        defaults.set(data, forKey: SearchSettings.storageKey)
        let settings = SearchSettings(defaults: defaults)
        #expect(settings.recoveryError != nil)
        #expect(settings.selectedEngine == nil)
        #expect(throws: (any Error).self) { try settings.select("builtin.google") }
        #expect(defaults.data(forKey: SearchSettings.storageKey) == data)
        try settings.reset()
        #expect(settings.selectedEngine?.id == SearchSettings.defaultEngineID)
        #expect(settings.recoveryError == nil)
    }

    @Test("missing selected ID does not silently switch providers")
    func missingID() throws {
        let defaults = try #require(UserDefaults(suiteName: "SearchTests.\(UUID().uuidString)"))
        defaults.set(
            Data(#"{"version":1,"selectedEngineID":"missing","customEngines":[]}"#.utf8),
            forKey: SearchSettings.storageKey
        )
        let settings = SearchSettings(defaults: defaults)
        #expect(settings.selectedEngine == nil)
        try settings.select("builtin.google")
        #expect(settings.selectedEngine?.id == "builtin.google")
    }

    @Test("Service snapshots supplied text before scheduling without modifying pasteboard")
    func service() throws {
        let settings = try settings()
        let scheduler = SearchMenuScheduler()
        var requests: [RoutingRequest] = []
        var errors: [any Error] = []
        let provider = SelectedTextSearchService(
            settings: { settings },
            scheduler: scheduler,
            route: { requests.append($0) },
            presentError: { errors.append($0) }
        )
        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }
        pasteboard.setString("C++ 🦊", forType: .string)
        let generation = pasteboard.changeCount
        var error: NSString?
        provider.searchSelectedText(pasteboard, userData: nil, error: &error)
        #expect(error == nil)
        #expect(requests.isEmpty)
        try settings.select("builtin.google")
        #expect(pasteboard.changeCount == generation)
        #expect(pasteboard.string(forType: .string) == "C++ 🦊")
        scheduler.runPendingCompletion()
        #expect(requests.count == 1)
        #expect(requests.first?.destination.url.host() == "duckduckgo.com")
        #expect(requests.first?.source == .selectedTextSearch)
        pasteboard.clearContents()
        provider.searchSelectedText(pasteboard, userData: nil, error: &error)
        #expect(error != nil)
        #expect(errors.isEmpty)
        scheduler.runPendingCompletion()
        #expect(requests.count == 1)
        #expect(errors.count == 1)
    }

    @Test("search ignores resolver and cannot become a recent route rule", arguments: [
        RoutingRequest.Source.selectedTextSearch, .clipboardSearch,
    ])
    func rules(source: RoutingRequest.Source) async throws {
        let request = try RoutingRequest(
            destination: IncomingURL("https://example.com/?q=private"),
            source: source
        )
        let client = RoutingDecisionClient { _, _ in
            Issue.record("Search must not consult the resolver")
            return .open(targetIdentifier: "target")
        }
        #expect(await client.decision(for: request, rules: []) == .ask)
        var entry = RoutingDecisionLogEntry(request: request, receivedAt: Date())
        entry.result = .opened(targetIdentifier: "target", targetDisplayLabel: "Browser")
        #expect(entry.ruleCandidate == nil)
        #expect(!String(reflecting: entry).contains("private"))
        let store = BrowserPickerStore(destination: request.destination, targets: [], allowsRememberingSelection: false)
        store.setRememberingSelection(true)
        #expect(!store.canRememberSelection)
        #expect(!store.effectiveRememberingSelection)
    }
}

@MainActor
@Suite("Clipboard search")
struct ClipboardSearchTests {
    @Test("clipboard hotkey reads once and snapshots text and engine before scheduling")
    func clipboardShortcut() async throws {
        let defaults = try #require(UserDefaults(suiteName: "ClipboardSearch.\(UUID().uuidString)"))
        let settings = SearchSettings(defaults: defaults)
        let registrar = KeyedRegistrarFake()
        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }
        pasteboard.setString("  C++\n🦊 https://example.com  ", forType: .string)
        let generation = pasteboard.changeCount
        var readCount = 0
        let discovery = BrowserDiscoveryFake()
        let launcher = BrowserLauncherFake()
        let log = RoutingDecisionLogStore()
        let dependencies = AppDependencies(
            browserDiscovery: discovery,
            browserLauncher: launcher,
            defaultBrowserClient: .development(status: .current),
            errorPresenter: RoutingErrorPresenterFake(),
            loginItemClient: .development(status: .disabled),
            routingDecisionClient: .exactHostRules,
            routingDecisionLogStore: log,
            preferencesStore: PreferencesStore(),
            readClipboardText: {
                readCount += 1
                return pasteboard.pasteboardItems?.first?.string(forType: .string)
            },
            globalHotKeyRegistrar: registrar,
            globalShortcutDefaults: defaults,
            searchSettings: settings
        )
        let delegate = AppDelegate(dependencies: dependencies)
        let scheduler = SearchMenuScheduler()
        delegate.pickerCoordinator = BrowserPickerCoordinator(
            dependencies: dependencies,
            menuActionScheduler: ImmediateMenuActionScheduler()
        ) { _, _, _, _ in BrowserPickerPresentationFake() }
        delegate.selectedTextSearchService = SelectedTextSearchService(
            settings: { settings },
            scheduler: scheduler,
            route: { [weak delegate] in delegate?.pickerCoordinator.route($0) },
            presentError: { Issue.record("Unexpected search error: \($0)") }
        )
        delegate.clipboardSearchShortcutSettings.setEnabled(true)
        #expect(readCount == 0)
        registrar.fire(identifier: .searchClipboard)
        #expect(readCount == 1)
        #expect(pasteboard.changeCount == generation)
        #expect(discovery.destinations.isEmpty)
        pasteboard.setString("changed", forType: .string)
        try settings.select("builtin.google")
        scheduler.runPendingCompletion()
        await delegate.pickerCoordinator.waitForPendingOperations()
        let destination = try #require(discovery.destinations.first)
        #expect(destination.url
            .absoluteString == "https://duckduckgo.com/?q=C%2B%2B%20%F0%9F%A6%8A%20https%3A%2F%2Fexample.com")
        #expect(discovery.destinations.count == 1)
        #expect(log.entries.first?.source == .clipboardSearch)
        #expect(!String(reflecting: log.entries).contains("C++"))
        #expect(delegate.pickerCoordinator.presentedStore?.canRememberSelection == false)
        #expect(launcher.openedRequests.isEmpty)
        delegate.pickerCoordinator.cancel()
        delegate.clipboardSearchShortcutSettings.unregister()
    }

    @Test("invalid clipboard text shows an error without routing", arguments: [
        nil, "", " \n\t ", String(repeating: "a", count: 2001),
    ] as [String?])
    func invalidClipboard(text: String?) {
        let errors = RoutingErrorPresenterFake()
        let discovery = BrowserDiscoveryFake()
        let log = RoutingDecisionLogStore()
        var dependencies = AppDependencies(
            browserDiscovery: discovery,
            browserLauncher: BrowserLauncherFake(),
            defaultBrowserClient: .development(status: .current),
            errorPresenter: errors,
            loginItemClient: .development(status: .disabled),
            routingDecisionClient: .exactHostRules,
            routingDecisionLogStore: log,
            preferencesStore: PreferencesStore()
        )
        dependencies.readClipboardText = { text }
        let delegate = AppDelegate(dependencies: dependencies)
        let scheduler = SearchMenuScheduler()
        delegate.selectedTextSearchService = SelectedTextSearchService(
            settings: { dependencies.searchSettings },
            scheduler: scheduler,
            route: { _ in Issue.record("Invalid clipboard text must not route") },
            presentError: { errors.present($0) }
        )
        delegate.searchClipboard()
        #expect(errors.presentedErrors.isEmpty)
        scheduler.runPendingCompletion()
        #expect(errors.presentedErrors.count == 1)
        #expect(discovery.destinations.isEmpty)
        #expect(log.entries.isEmpty)
    }
}

@MainActor
private final class SearchMenuScheduler: MenuActionScheduling {
    private var actions: [@MainActor () -> Void] = []

    func schedule(_ action: @escaping @MainActor () -> Void) {
        actions.append(action)
    }

    func runPendingCompletion() {
        let pending = actions
        actions.removeAll()
        for action in pending {
            action()
        }
    }
}
