// Deterministic fixtures and their review window intentionally live together.
// swiftlint:disable file_length
#if DEBUG
    import AppKit
    import KatabroCore
    import SwiftUI

    struct DevelopmentUIError: LocalizedError {
        let message: String

        var errorDescription: String? {
            message
        }
    }

    enum DevelopmentUISurface: String, CaseIterable {
        case menu
        case onboarding
        case picker
        case settings
        case screenURLs = "screen-urls"
    }

    enum DevelopmentUIState: String, CaseIterable {
        case normal
        case selectedTextSearch = "selected-text-search"
        case loading
        case noBrowsers = "no-browsers"
        case browserDiscoveryError = "browser-discovery-error"
        case serviceErrors = "service-errors"
        case manyBrowsers = "many-browsers"
        case fileURL = "file-url"
        case browserProfiles = "browser-profiles"
        case scriptSetup = "script-setup"
        case scriptReplace = "script-replace"
        case recentRoutes = "recent-routes"
        case recentRoutesEmpty = "recent-routes-empty"
        case noURLs = "no-urls"
        case manyURLs = "many-urls"
        case screenCaptureDenied = "screen-capture-denied"
        case visionUnavailable = "vision-unavailable"

        var settingsInitialPane: SettingsPane {
            switch self {
            case .normal, .serviceErrors, .noURLs, .manyURLs, .screenCaptureDenied, .visionUnavailable:
                .general
            case .selectedTextSearch:
                .search
            case .recentRoutes, .recentRoutesEmpty:
                .rules
            case .loading, .noBrowsers, .browserDiscoveryError, .manyBrowsers, .fileURL, .browserProfiles, .scriptSetup,
                 .scriptReplace:
                .browsers
            }
        }

        var launcherHelperInstallationState: LauncherHelperInstallationState {
            switch self {
            case .browserProfiles:
                .current
            case .scriptReplace:
                .custom
            default:
                .missing
            }
        }
    }

    enum DevelopmentUIAppearance: String, CaseIterable {
        case system
        case light
        case dark

        var colorScheme: ColorScheme? {
            switch self {
            case .system:
                nil
            case .light:
                .light
            case .dark:
                .dark
            }
        }
    }

    struct DevelopmentUIConfiguration: Equatable {
        static let surfaceArgument = "--ui-review"
        static let stateArgument = "--ui-state"
        static let appearanceArgument = "--ui-appearance"
        static let preferencesSuiteArgument = "--ui-preferences-suite"
        static let resetPreferencesArgument = "--ui-reset-preferences"
        let surface: DevelopmentUISurface
        let state: DevelopmentUIState
        var appearance = DevelopmentUIAppearance.system
        var preferencesSuite: String?
        var resetsPreferences = false
        var pickerEdge: String?

        var windowTitle: String {
            "Katabro UI Review — \(surface.rawValue.capitalized)"
        }

        static func current(
            arguments: [String] = ProcessInfo.processInfo.arguments
        ) -> Self? {
            guard
                let surfaceValue = value(
                    following: surfaceArgument,
                    in: arguments
                ),
                let surface = DevelopmentUISurface(
                    rawValue: surfaceValue
                )
            else {
                return nil
            }

            let state = value(
                following: stateArgument,
                in: arguments
            ).flatMap(DevelopmentUIState.init(rawValue:)) ?? .normal
            let appearance = value(
                following: appearanceArgument,
                in: arguments
            ).flatMap(DevelopmentUIAppearance.init(rawValue:)) ?? .system
            let preferencesSuite = value(
                following: preferencesSuiteArgument,
                in: arguments
            )

            return Self(
                surface: surface,
                state: state,
                appearance: appearance,
                preferencesSuite: preferencesSuite,
                resetsPreferences: arguments.contains(
                    resetPreferencesArgument
                ),
                pickerEdge: value(following: "--ui-picker-edge", in: arguments)
            )
        }

        func pickerPointer(in frame: CGRect) -> CGPoint? {
            switch pickerEdge {
            case "left": CGPoint(x: frame.minX, y: frame.midY)
            case "right": CGPoint(x: frame.maxX - 1, y: frame.midY)
            case "top": CGPoint(x: frame.midX, y: frame.maxY - 1)
            case "bottom": CGPoint(x: frame.midX, y: frame.minY)
            case "top-left": CGPoint(x: frame.minX, y: frame.maxY - 1)
            case "top-right": CGPoint(x: frame.maxX - 1, y: frame.maxY - 1)
            case "bottom-left": CGPoint(x: frame.minX, y: frame.minY)
            case "bottom-right": CGPoint(x: frame.maxX - 1, y: frame.minY)
            default: nil
            }
        }

        private static func value(
            following argument: String,
            in arguments: [String]
        ) -> String? {
            guard
                let index = arguments.firstIndex(of: argument),
                arguments.indices.contains(index + 1)
            else {
                return nil
            }

            return arguments[index + 1]
        }
    }

    @MainActor
    private final class DevelopmentFolderReadState {
        var available = true
    }

    @MainActor
    enum DevelopmentUIFixtures { // swiftlint:disable:this type_body_length
        // swiftlint:disable:next cyclomatic_complexity function_body_length
        static func dependencies(
            for state: DevelopmentUIState,
            preferencesSuite: String? = nil,
            resetsPreferences: Bool = false
        ) -> AppDependencies {
            let serviceError = state == .serviceErrors
                ? "The development fixture could not update this system setting."
                : nil
            let discoveredBrowsers: [BrowserApplication]
            let discoveryBehavior: DevelopmentBrowserDiscovery.Behavior

            switch state {
            case .loading:
                discoveredBrowsers = []
                discoveryBehavior = .loading
            case .noBrowsers:
                discoveredBrowsers = []
                discoveryBehavior = .browsers([])
            case .browserDiscoveryError:
                discoveredBrowsers = []
                discoveryBehavior = .error(
                    DevelopmentUIError(
                        message: "The development fixture could not query Launch Services."
                    )
                )
            case .manyBrowsers:
                discoveredBrowsers = browsers(
                    count: 12
                )
                discoveryBehavior = .browsers(
                    discoveredBrowsers
                )
            case .normal, .serviceErrors, .fileURL, .browserProfiles, .scriptSetup, .scriptReplace, .recentRoutes,
                 .recentRoutesEmpty, .noURLs, .manyURLs, .screenCaptureDenied, .visionUnavailable, .selectedTextSearch:
                discoveredBrowsers = browsers(
                    count: 4
                )
                discoveryBehavior = .browsers(
                    discoveredBrowsers
                )
            }

            let initialPreferences = AppPreferences(
                browserOrder: discoveredBrowsers.map(
                    \.browser.bundleIdentifier
                ),
                pickerShortcuts: pickerShortcuts(
                    for: state
                ),
                hasCompletedOnboarding: true,
                exactHostRoutingRules: exactHostRoutingRules(
                    for: state
                )
            )
            let preferencesStore: PreferencesStore
            let configurationFolderClient: ConfigurationFolderClient
            let profileStore = BrowserProfileStore(
                profilesByBrowserIdentifier: state == .browserProfiles
                    ? developmentProfiles
                    : [:],
                preservesUnbookmarkedProfiles: true
            )
            let userScriptBridge = UserScriptBridge(
                initialInstallationState: state.launcherHelperInstallationState
            ) { true }
            let routingDecisionLogStore = RoutingDecisionLogStore()

            if state == .recentRoutes {
                seedRecentRoutes(in: routingDecisionLogStore)
            }

            if let preferencesSuite {
                let suiteName = "com.zbiljic.katabro.ui-review.\(preferencesSuite)"

                if let userDefaults = UserDefaults(suiteName: suiteName) {
                    if resetsPreferences {
                        userDefaults.removePersistentDomain(
                            forName: suiteName
                        )
                    }
                    preferencesStore = PreferencesStore.live(
                        userDefaults: userDefaults,
                        iCloudClient: nil,
                        defaultPreferences: initialPreferences
                    )
                } else {
                    preferencesStore = PreferencesStore(
                        initialPreferences: initialPreferences,
                        syncMethod: .thisMac
                    )
                }
            } else {
                preferencesStore = PreferencesStore(
                    initialPreferences: initialPreferences,
                    initialSyncStatus: state == .serviceErrors
                        ? .localOnly
                        : .available,
                    syncMethod: state == .serviceErrors ? .iCloud : .thisMac
                )
            }

            if preferencesSuite == nil, state == .normal || state == .serviceErrors {
                let snapshot = preferencesStore.browserSettingsSnapshot()
                let fixtureReadState = DevelopmentFolderReadState()
                let fakeClient = FilePreferencesClient(
                    injectedRead: {
                        !fixtureReadState.available
                            ? .unavailable
                            : .snapshot(snapshot, bytes: (try? snapshot.encodedData()) ?? Data())
                    },
                    injectedWrite: { _ in state != .serviceErrors },
                    displayName: "Shared Katabro",
                    displayLocation: "~/Documents/Shared Katabro"
                )
                _ = preferencesStore.configureFolderSync(
                    client: fakeClient,
                    displayName: "Shared Katabro"
                )
                fixtureReadState.available = state != .serviceErrors
                if state == .serviceErrors {
                    preferencesStore.refreshActiveSync()
                }
                let chooserSnapshot = BrowserSettingsSnapshot(
                    browserOrder: ["com.example.remote"],
                    pickerShortcuts: [:],
                    exactHostRoutingRules: []
                )
                let chooserURL = URL(fileURLWithPath: "/fixture/Shared Katabro", isDirectory: true)
                configurationFolderClient = ConfigurationFolderClient(
                    chooseDirectory: { chooserURL },
                    makeClient: { _ in
                        FilePreferencesClient(
                            injectedRead: {
                                state == .serviceErrors
                                    ? .unavailable
                                    : .snapshot(
                                        chooserSnapshot,
                                        bytes: (try? chooserSnapshot.encodedData()) ?? Data()
                                    )
                            },
                            injectedWrite: { _ in state != .serviceErrors },
                            displayName: "Shared Katabro",
                            displayLocation: "~/Documents/Shared Katabro"
                        )
                    }
                )
            } else {
                configurationFolderClient = ConfigurationFolderClient { nil }
            }

            return AppDependencies(
                browserDiscovery: DevelopmentBrowserDiscovery(
                    behavior: discoveryBehavior
                ),
                browserLauncher: DevelopmentBrowserLauncher(),
                defaultBrowserClient: .development(
                    status: state == .serviceErrors ? .notCurrent : .current,
                    lastError: serviceError
                ),
                errorPresenter: DevelopmentRoutingErrorPresenter(),
                loginItemClient: .development(
                    status: state == .serviceErrors ? .disabled : .enabled,
                    lastError: serviceError
                ),
                routingDecisionClient: .exactHostRules,
                routingDecisionLogStore: routingDecisionLogStore,
                browserProfileStore: profileStore,
                preferencesStore: preferencesStore,
                clipboardURLClient: .development(
                    url: clipboardURL(
                        for: state
                    )
                ),
                readClipboardText: { "Katabro clipboard C++ 🦊" },
                openServiceShortcutSettings: { state != .serviceErrors },
                settingsNavigationStore: SettingsNavigationStore(
                    selectedPane: state.settingsInitialPane
                ),
                configurationFolderClient: configurationFolderClient,
                userScriptBridge: userScriptBridge,
                allowsSystemProfileConfiguration: state == .scriptSetup || state == .scriptReplace,
                screenCaptureClient: ScreenCaptureClient(
                    authorizationStatus: { state == .screenCaptureDenied ? .notAuthorized : .authorized },
                    requestAuthorization: { true },
                    capture: {
                        guard state != .serviceErrors else {
                            throw ScreenCaptureClientError.captureFailed
                        }
                        return screenCaptureFixtureImage()
                    }
                ),
                visionURLRecognitionClient: VisionURLRecognitionClient(
                    isAvailable: { state != .visionUnavailable },
                    recognizeURLs: { _ in
                        guard state != .noURLs else { return [] }
                        return screenURLFixtures(count: state == .manyURLs ? 12 : 3)
                    }
                ),
                globalHotKeyRegistrar: DevelopmentGlobalHotKeyRegistrar(),
                globalShortcutDefaults: developmentShortcutDefaults(
                    for: state,
                    preferencesSuite: preferencesSuite,
                    resetsPreferences: resetsPreferences
                ),
                searchSettings: SearchSettings(defaults: developmentSearchDefaults(
                    state: state, preferencesSuite: preferencesSuite, resetsPreferences: resetsPreferences
                ))
            )
        }

        private static func developmentSearchDefaults(
            state: DevelopmentUIState, preferencesSuite: String?, resetsPreferences: Bool
        ) -> UserDefaults {
            let suite = "com.zbiljic.katabro.ui-review.\(preferencesSuite ?? state.rawValue).search"
            guard let defaults = UserDefaults(suiteName: suite) else {
                fatalError("Could not create isolated search fixture defaults")
            }
            if preferencesSuite == nil || resetsPreferences {
                defaults.removePersistentDomain(forName: suite)
            }
            return defaults
        }

        private static func developmentShortcutDefaults(
            for state: DevelopmentUIState,
            preferencesSuite: String?,
            resetsPreferences: Bool
        ) -> UserDefaults {
            let suite = preferencesSuite.map { "com.zbiljic.katabro.ui-review.\($0).shortcuts" }
                ?? "com.zbiljic.katabro.shortcut-fixture.\(state.rawValue)"
            guard let defaults = UserDefaults(suiteName: suite) else {
                fatalError("Could not create isolated global shortcut fixture defaults")
            }
            if preferencesSuite == nil || resetsPreferences {
                defaults.removePersistentDomain(forName: suite)
            }
            return defaults
        }

        private static func screenCaptureFixtureImage() -> CGImage {
            guard
                let context = CGContext(
                    data: nil,
                    width: 1,
                    height: 1,
                    bitsPerComponent: 8,
                    bytesPerRow: 4,
                    space: CGColorSpaceCreateDeviceRGB(),
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                ),
                let image = context.makeImage()
            else {
                preconditionFailure("Could not create the deterministic screen capture fixture")
            }
            return image
        }

        private static func screenURLFixtures(count: Int) -> [DetectedURL] {
            (1 ... count).compactMap { index in
                try? DetectedURL(
                    destination: IncomingURL("https://screen\(index).example/path?item=\(index)")
                )
            }
        }

        private static func clipboardURL(
            for state: DevelopmentUIState
        ) -> URL? {
            let rawValue = switch state {
            case .manyBrowsers:
                "https://documentation.preview.long-subdomain.example.com/guides/browser-routing?source=clipboard-fixture"
            case .selectedTextSearch:
                "https://duckduckgo.com/?q=Katabro%20search"
            case .fileURL:
                "file:///fixture/index.html"
            default:
                "https://example.com"
            }

            return URL(string: rawValue)
        }

        static func browsers(
            for state: DevelopmentUIState
        ) -> [BrowserApplication] {
            switch state {
            case .loading, .noBrowsers, .browserDiscoveryError:
                []
            case .manyBrowsers:
                browsers(
                    count: 12
                )
            case .normal, .serviceErrors, .fileURL, .browserProfiles, .scriptSetup, .scriptReplace, .recentRoutes,
                 .recentRoutesEmpty, .noURLs, .manyURLs, .screenCaptureDenied, .visionUnavailable, .selectedTextSearch:
                browsers(
                    count: 4
                )
            }
        }

        static func pickerStore(
            for state: DevelopmentUIState,
            pickerShortcuts: [String: PickerShortcut]? = nil,
            pickerPreferences: BrowserPickerPreferences = BrowserPickerPreferences()
        ) -> BrowserPickerStore {
            let rawDestination = switch state {
            case .selectedTextSearch:
                "https://duckduckgo.com/?q=Katabro%20search"
            case .fileURL:
                "file:///fixture/index.html"
            case .manyBrowsers:
                "https://documentation.preview.long-subdomain.example.com/guides/browser-routing?source=fixture"
            default:
                "https://example.com"
            }
            let destination = try? IncomingURL(rawDestination)

            return BrowserPickerStore(
                destination: destination ?? fallbackDestination(),
                targets: pickerTargets(for: state),
                pickerShortcuts: pickerShortcuts ?? self.pickerShortcuts(for: state),
                pickerPreferences: pickerPreferences,
                allowsRememberingSelection: state != .selectedTextSearch
            )
        }

        static func pickerHeight(
            for state: DevelopmentUIState,
            pickerPreferences: BrowserPickerPreferences = BrowserPickerPreferences()
        ) -> CGFloat {
            let store = pickerStore(for: state, pickerPreferences: pickerPreferences)
            return BrowserPickerLayout(
                preferences: store.pickerPreferences,
                targetCount: store.targets.count,
                includesRememberFooter: store.canRememberSelection
            ).height
        }

        private static func fallbackDestination() -> IncomingURL {
            do {
                return try IncomingURL(
                    "https://example.com"
                )
            } catch {
                preconditionFailure(
                    "The static development URL must be valid: \(error)"
                )
            }
        }

        private static func exactHostRoutingRules(
            for state: DevelopmentUIState
        ) -> [ExactHostRoutingRule] {
            let definitions: [(String, String)] = switch state {
            case .normal:
                [
                    ("example.com", "com.example.browser"),
                    ("developer.apple.com", "com.example.research"),
                ]
            case .recentRoutes:
                [
                    ("exact.example.com", "com.example.browser"),
                    ("replace.example.com", "com.example.previous"),
                ]
            default:
                []
            }

            return definitions.compactMap { host, targetIdentifier in
                ExactHostRoutingRule(
                    host: host,
                    targetIdentifier: targetIdentifier
                )
            }
        }

        // swiftlint:disable:next function_body_length
        private static func seedRecentRoutes(
            in store: RoutingDecisionLogStore
        ) {
            seedRecentRoute(
                in: store,
                id: "00000000-0000-0000-0000-000000000201",
                timestamp: 1_777_777_201,
                url: "https://exact.example.com/fixture/private-path?secret=one#hidden",
                source: .system,
                decision: .exactHostRule(
                    targetDisplayLabel: "Example Browser"
                ),
                result: .opened(
                    targetIdentifier: "com.example.browser",
                    targetDisplayLabel: "Example Browser"
                )
            )
            seedRecentRoute(
                in: store,
                id: "00000000-0000-0000-0000-000000000202",
                timestamp: 1_777_777_202,
                url: "https://create.example.com/fixture/private-path?secret=two#hidden",
                source: .commandLine,
                decision: .browserPicker(reason: .noMatchingRule),
                result: .opened(
                    targetIdentifier: "com.example.create:profile:work",
                    targetDisplayLabel: "Work — Example Browser"
                )
            )
            seedRecentRoute(
                in: store,
                id: "00000000-0000-0000-0000-000000000203",
                timestamp: 1_777_777_203,
                url: "https://replace.example.com/fixture/private-path?secret=three#hidden",
                source: .customURL,
                decision: .browserPicker(reason: .savedTargetUnavailable),
                result: .opened(
                    targetIdentifier: "com.example.replacement:private",
                    targetDisplayLabel: "Private Window — Example Browser"
                )
            )
            seedRecentRoute(
                in: store,
                id: "00000000-0000-0000-0000-000000000204",
                timestamp: 1_777_777_204,
                url: "https://copied.example.com/fixture/private-path?secret=four#hidden",
                source: .system,
                decision: .browserPicker(reason: .noMatchingRule),
                result: .copiedLink
            )
            seedRecentRoute(
                in: store,
                id: "00000000-0000-0000-0000-000000000205",
                timestamp: 1_777_777_205,
                url: "https://cancelled.example.com/fixture/private-path?secret=five#hidden",
                source: .commandLine,
                decision: .browserPicker(reason: .noMatchingRule),
                result: .cancelled
            )
            seedRecentRoute(
                in: store,
                id: "00000000-0000-0000-0000-000000000206",
                timestamp: 1_777_777_206,
                url: "https://failed.example.com/fixture/private-path?secret=six#hidden",
                source: .customURL,
                decision: .browserPicker(reason: .noMatchingRule),
                result: .failed(.openingTarget)
            )
        }

        // swiftlint:disable:next function_parameter_count
        private static func seedRecentRoute(
            in store: RoutingDecisionLogStore,
            id: String,
            timestamp: TimeInterval,
            url: String,
            source: RoutingRequest.Source,
            decision: RoutingDecisionLogEntry.Decision,
            result: RoutingDecisionLogEntry.Result
        ) {
            guard
                let requestID = UUID(uuidString: id),
                let destination = try? IncomingURL(url)
            else {
                preconditionFailure("Static recent-route fixtures must be valid.")
            }

            let request = RoutingRequest(
                id: requestID,
                destination: destination,
                source: source
            )
            store.receive(
                request,
                at: Date(timeIntervalSince1970: timestamp)
            )
            store.updateDecision(for: requestID, to: decision)
            store.updateResult(for: requestID, to: result)
        }

        private static func browsers(
            count: Int
        ) -> [BrowserApplication] {
            let definitions = [
                ("com.apple.Safari", "Safari", "safari"),
                ("com.google.Chrome", "Google Chrome", "globe"),
                ("org.mozilla.firefox", "Firefox", "flame"),
                ("company.thebrowser.Browser", "Arc", "circle.grid.2x2"),
                ("com.microsoft.edgemac", "Microsoft Edge", "square.stack.3d.up"),
                ("com.brave.Browser", "Brave Browser", "shield"),
                ("com.operasoftware.Opera", "Opera", "circle"),
                ("com.vivaldi.Vivaldi", "Vivaldi", "v.square"),
                ("org.chromium.Chromium", "Chromium", "gearshape.2"),
                ("com.kagi.kagimacOS", "Orion", "sparkles"),
                (
                    "com.duckduckgo.macos.browser",
                    "DuckDuckGo Privacy Browser — Long Name Fixture",
                    "hand.raised"
                ),
                (
                    "com.apple.SafariTechnologyPreview",
                    "Safari Technology Preview — Long Name Fixture",
                    "hammer"
                ),
            ]

            return definitions.prefix(count).map { identifier, name, symbol in
                BrowserApplication(
                    browser: Browser(
                        bundleIdentifier: identifier,
                        displayName: name
                    ),
                    applicationURL: URL(
                        fileURLWithPath: "/Applications/\(name).app"
                    ),
                    icon: NSImage(
                        systemSymbolName: symbol,
                        accessibilityDescription: name
                    ) ?? NSImage(
                        size: NSSize(
                            width: 32,
                            height: 32
                        )
                    )
                )
            }
        }

        private static func pickerShortcuts(
            for state: DevelopmentUIState
        ) -> [String: PickerShortcut] {
            guard
                state != .loading,
                state != .noBrowsers,
                state != .browserDiscoveryError
            else {
                return [:]
            }

            let definitions = [
                ("com.apple.Safari", "s"),
                ("com.google.Chrome", "c"),
                ("org.mozilla.firefox", "f"),
                ("company.thebrowser.Browser", "a"),
                ("com.microsoft.edgemac", "e"),
                ("com.brave.Browser", "b"),
            ]
            let assignmentCount = state == .manyBrowsers ? definitions.count : 2

            return Dictionary(
                uniqueKeysWithValues: definitions.prefix(assignmentCount).compactMap { identifier, value in
                    PickerShortcut(value).map {
                        (identifier, $0)
                    }
                }
            )
        }

        private static let developmentProfiles: [String: [BrowserProfile]] = [
            "com.google.chrome": [
                BrowserProfile(
                    identifier: "Default",
                    displayName: "Personal",
                    launchValue: "Default",
                    family: .chromium
                ),
                BrowserProfile(
                    identifier: "Profile 2",
                    displayName: "Work",
                    launchValue: "Profile 2",
                    family: .chromium
                ),
            ],
            "org.mozilla.firefox": [
                BrowserProfile(
                    identifier: "Profiles/dev-edition-default",
                    displayName: "Developer",
                    launchValue: "/Users/reviewer/Library/Application Support/Firefox/Profiles/dev-edition-default",
                    family: .firefox
                ),
            ],
        ]

        private static func pickerTargets(
            for state: DevelopmentUIState
        ) -> [BrowserLaunchTarget] {
            let browsers = browsers(for: state)
            let store = BrowserProfileStore(
                profilesByBrowserIdentifier: state == .browserProfiles
                    ? developmentProfiles
                    : [:],
                preservesUnbookmarkedProfiles: true
            )
            return store.targets(
                for: browsers,
                includesArgumentTargets: state == .browserProfiles
            )
        }
    }

    @MainActor
    private struct DevelopmentBrowserDiscovery: BrowserDiscovering {
        enum Behavior {
            case browsers([BrowserApplication])
            case error(any Error)
            case loading
        }

        let behavior: Behavior

        func browsers(
            for _: IncomingURL
        ) async throws -> [BrowserApplication] {
            switch behavior {
            case let .browsers(browsers):
                return browsers
            case let .error(error):
                throw error
            case .loading:
                try await Task.sleep(
                    for: .seconds(3600)
                )
                return []
            }
        }
    }

    @MainActor
    private struct DevelopmentBrowserLauncher: BrowserLaunching {
        func open(
            _: IncomingURL,
            with _: BrowserLaunchTarget
        ) async throws {}
    }

    @MainActor
    private final class DevelopmentGlobalHotKeyRegistrar: GlobalHotKeyRegistering {
        private var handlers: [
            GlobalHotKeyIdentifier: @MainActor (GlobalHotKeyInvocation) -> Void
        ] = [:]
        private var shortcuts: [GlobalHotKeyIdentifier: GlobalShortcut] = [:]

        func register(
            _ shortcut: GlobalShortcut,
            for identifier: GlobalHotKeyIdentifier,
            handler: @escaping @MainActor (GlobalHotKeyInvocation) -> Void
        ) -> GlobalHotKeyRegistrationResult {
            if shortcuts.contains(where: { $0.key != identifier && $0.value == shortcut }) {
                return .conflict
            }
            shortcuts[identifier] = shortcut
            handlers[identifier] = handler
            return .registered
        }

        func unregister(_ identifier: GlobalHotKeyIdentifier) {
            shortcuts.removeValue(forKey: identifier)
            handlers.removeValue(forKey: identifier)
        }
    }

    @MainActor
    private struct DevelopmentRoutingErrorPresenter: RoutingErrorPresenting {
        func present(
            _: any Error
        ) {}
    }

    struct DevelopmentUIReviewView: View {
        let configuration: DevelopmentUIConfiguration
        let dependencies: AppDependencies
        let clipboardURLSnapshotStore: ClipboardURLSnapshotStore
        let onboardingCoordinator: OnboardingWindowCoordinator
        let pickerCoordinator: BrowserPickerCoordinator
        @State private var menuBarShortcutSettings: GlobalShortcutSettings
        @State private var clipboardURLShortcutSettings: GlobalShortcutSettings
        @State private var clipboardSearchShortcutSettings: GlobalShortcutSettings
        @State private var screenURLCaptureSettings: ScreenURLCaptureSettings

        init(
            configuration: DevelopmentUIConfiguration,
            dependencies: AppDependencies,
            clipboardURLSnapshotStore: ClipboardURLSnapshotStore,
            onboardingCoordinator: OnboardingWindowCoordinator,
            pickerCoordinator: BrowserPickerCoordinator
        ) {
            self.configuration = configuration
            self.dependencies = dependencies
            self.clipboardURLSnapshotStore = clipboardURLSnapshotStore
            self.onboardingCoordinator = onboardingCoordinator
            self.pickerCoordinator = pickerCoordinator
            let screenURLCaptureSettings = ScreenURLCaptureSettings(
                defaults: dependencies.globalShortcutDefaults,
                registrar: dependencies.globalHotKeyRegistrar,
                screenCaptureClient: dependencies.screenCaptureClient,
                isCaptureAvailable: dependencies.visionURLRecognitionClient.isAvailable()
            )
            let clipboardURLShortcutSettings = GlobalShortcutSettings(
                configuration: .init(
                    identifier: .openURLFromClipboard,
                    enabledKey: AppDelegate.clipboardShortcutEnabledKey,
                    shortcutKey: AppDelegate.clipboardShortcutKey,
                    defaultShortcut: .openURLFromClipboardDefault,
                    registrationAllowed: true
                ),
                defaults: dependencies.globalShortcutDefaults,
                registrar: dependencies.globalHotKeyRegistrar
            ) {
                clipboardURLSnapshotStore.refresh()
                pickerCoordinator.openClipboardURL(clipboardURLSnapshotStore.url)
            }
            let clipboardSearchShortcutSettings = GlobalShortcutSettings(
                configuration: AppDelegate.clipboardSearchShortcutConfiguration,
                defaults: dependencies.globalShortcutDefaults,
                registrar: dependencies.globalHotKeyRegistrar
            )
            let menuBarShortcutSettings = GlobalShortcutSettings(
                configuration: .init(
                    identifier: .showKatabroMenu,
                    enabledKey: AppDelegate.menuBarShortcutEnabledKey,
                    shortcutKey: AppDelegate.menuBarShortcutKey,
                    defaultShortcut: .showKatabroMenuDefault,
                    registrationAllowed: true
                ),
                defaults: dependencies.globalShortcutDefaults,
                registrar: dependencies.globalHotKeyRegistrar
            )
            if configuration.surface == .menu, configuration.state == .normal {
                screenURLCaptureSettings.setEnabled(true)
                clipboardURLShortcutSettings.setEnabled(true)
            }
            if configuration.surface != .screenURLs {
                screenURLCaptureSettings.start()
                clipboardURLShortcutSettings.start()
                menuBarShortcutSettings.start()
                clipboardSearchShortcutSettings.start()
            }
            _screenURLCaptureSettings = State(initialValue: screenURLCaptureSettings)
            _clipboardURLShortcutSettings = State(initialValue: clipboardURLShortcutSettings)
            _clipboardSearchShortcutSettings = State(initialValue: clipboardSearchShortcutSettings)
            _menuBarShortcutSettings = State(initialValue: menuBarShortcutSettings)
        }

        var body: some View {
            Group {
                switch configuration.surface {
                case .settings:
                    SettingsView(
                        searchSettings: dependencies.searchSettings,
                        browserDiscovery: dependencies.browserDiscovery,
                        browserProfileStore: dependencies.browserProfileStore,
                        defaultBrowserClient: dependencies.defaultBrowserClient,
                        loginItemClient: dependencies.loginItemClient,
                        menuBarShortcutSettings: menuBarShortcutSettings,
                        clipboardURLShortcutSettings: clipboardURLShortcutSettings,
                        clipboardSearchShortcutSettings: clipboardSearchShortcutSettings,
                        openServiceShortcutSettings: dependencies.openServiceShortcutSettings,
                        screenURLCaptureSettings: screenURLCaptureSettings,
                        screenCaptureClient: dependencies.screenCaptureClient,
                        visionURLRecognitionClient: dependencies.visionURLRecognitionClient,
                        preferencesStore: dependencies.preferencesStore,
                        routingDecisionLogStore: dependencies.routingDecisionLogStore,
                        navigationStore: dependencies.settingsNavigationStore,
                        configurationFolderClient: dependencies.configurationFolderClient,
                        userScriptBridge: dependencies.userScriptBridge,
                        allowsSystemProfileConfiguration: dependencies.allowsSystemProfileConfiguration,
                        onPreviewPicker: pickerCoordinator.preview
                    )
                case .onboarding:
                    OnboardingView(
                        defaultBrowserClient: dependencies.defaultBrowserClient,
                        preferencesStore: dependencies.preferencesStore,
                        clipboardURLShortcutSettings: clipboardURLShortcutSettings
                    ) {}
                case .picker:
                    DevelopmentPickerReviewView(
                        state: configuration.state,
                        preferencesStore: dependencies.preferencesStore
                    )
                case .menu:
                    MenuBarView(
                        clipboardURLSnapshotStore: clipboardURLSnapshotStore,
                        clipboardURLShortcutSettings: clipboardURLShortcutSettings,
                        defaultBrowserClient: dependencies.defaultBrowserClient,
                        onboardingCoordinator: onboardingCoordinator,
                        onOpenClipboardURL: {
                            clipboardURLSnapshotStore.refresh()
                            pickerCoordinator.openClipboardURL(clipboardURLSnapshotStore.url)
                        },
                        screenURLCaptureCoordinator: ScreenURLCaptureCoordinator(
                            dependencies: dependencies,
                            pickerCoordinator: pickerCoordinator
                        ),
                        screenURLCaptureSettings: screenURLCaptureSettings,
                        preferencesStore: dependencies.preferencesStore,
                        settingsActionScheduler: DeferredMainQueueActionScheduler(),
                        settingsNavigationStore: dependencies.settingsNavigationStore
                    )
                    .padding(12)
                    .frame(width: 280)
                case .screenURLs:
                    DevelopmentScreenURLReviewView(state: configuration.state)
                }
            }
            .preferredColorScheme(
                configuration.appearance.colorScheme
            )
        }
    }

    private struct DevelopmentPickerReviewView: View {
        @State private var store: BrowserPickerStore
        @State private var selectedBrowserName: String?
        @State private var selectionCount = 0
        @State private var copyCount = 0
        @State private var cancellationCount = 0
        let preferencesStore: PreferencesStore

        init(state: DevelopmentUIState, preferencesStore: PreferencesStore) {
            self.preferencesStore = preferencesStore
            _store = State(
                initialValue: DevelopmentUIFixtures.pickerStore(
                    for: state,
                    pickerShortcuts: preferencesStore.pickerShortcuts,
                    pickerPreferences: preferencesStore.pickerPreferences
                )
            )
        }

        var body: some View {
            VStack(spacing: 4) {
                BrowserPickerView(
                    store: store,
                    onSelect: recordSelection,
                    onCopyLink: { copyCount += 1 },
                    onCancel: { cancellationCount += 1 }
                )

                Text(selectionReceipt)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .accessibilityLabel("Picker selection receipt")
                    .accessibilityValue(selectionReceipt)
                    .accessibilityIdentifier(AccessibilityIdentifier.pickerSelectionReceipt)

                Text(cancellationReceipt)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .accessibilityLabel("Picker cancellation receipt")
                    .accessibilityValue(cancellationReceipt)
                    .accessibilityIdentifier(AccessibilityIdentifier.pickerCancellationReceipt)

                Text(copyReceipt)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .accessibilityLabel("Picker copy receipt")
                    .accessibilityValue(copyReceipt)
                    .accessibilityIdentifier(AccessibilityIdentifier.pickerCopyReceipt)
            }
            .frame(minHeight: pickerLayout.height, alignment: .top)
        }

        private var pickerLayout: BrowserPickerLayout {
            BrowserPickerLayout(
                preferences: store.pickerPreferences,
                targetCount: store.targets.count,
                includesRememberFooter: store.canRememberSelection
            )
        }

        private var selectionReceipt: String {
            selectedBrowserName.map {
                "\($0) selected \(selectionCount) time\(selectionCount == 1 ? "" : "s")"
            } ?? "No browser selected"
        }

        private var cancellationReceipt: String {
            cancellationCount == 0
                ? "Picker not cancelled"
                : "Picker cancelled \(cancellationCount) time\(cancellationCount == 1 ? "" : "s")"
        }

        private var copyReceipt: String {
            copyCount == 0
                ? "Link not copied"
                : "Link copied \(copyCount) time\(copyCount == 1 ? "" : "s")"
        }

        private func recordSelection(
            _ target: BrowserLaunchTarget,
            remembersSelection _: Bool
        ) {
            selectedBrowserName = target.displayName
            selectionCount += 1
        }
    }

    private struct DevelopmentScreenURLReviewView: View {
        @State private var selectionCount = 0
        @State private var cancellationCount = 0
        @State private var selectedReceipt = "No selection"
        @State private var didSelect = false
        @State private var didCancel = false
        let store: ScreenURLPickerStore

        init(state: DevelopmentUIState) {
            let urls = Self.urls(count: state == .manyURLs ? 12 : 3)
            let pickerState: ScreenURLPickerStore.State = switch state {
            case .loading: .loading
            case .noURLs: .empty
            case .screenCaptureDenied: .permissionRequired
            case .visionUnavailable: .visionUnavailable
            case .serviceErrors: .captureFailed
            default: .results(urls)
            }
            store = ScreenURLPickerStore(state: pickerState)
        }

        var body: some View {
            VStack(spacing: 4) {
                ScreenURLPickerView(
                    store: store,
                    onSelect: { selection in
                        guard !didSelect else { return }
                        didSelect = true
                        selectionCount += 1
                        selectedReceipt = switch selection {
                        case let .url(index): "URL \(index + 1)"
                        case .all: "Open all"
                        }
                    },
                    onCancel: {
                        guard !didCancel else { return }
                        didCancel = true
                        cancellationCount += 1
                    }
                )
                Text("Selections: \(selectionCount) — \(selectedReceipt)")
                    .accessibilityIdentifier(AccessibilityIdentifier.screenURLSelectionReceipt)
                Text("Cancellations: \(cancellationCount)")
                    .accessibilityIdentifier(AccessibilityIdentifier.screenURLCancellationReceipt)
            }
        }

        private static func urls(count: Int) -> [DetectedURL] {
            (1 ... count).compactMap { index in
                try? DetectedURL(destination: IncomingURL("https://screen\(index).example/path?item=\(index)"))
            }
        }
    }

    @MainActor
    final class DevelopmentUIWindowCoordinator: NSObject, NSWindowDelegate {
        private let configuration: DevelopmentUIConfiguration
        private let dependencies: AppDependencies
        private let clipboardURLSnapshotStore: ClipboardURLSnapshotStore
        private let onboardingCoordinator: OnboardingWindowCoordinator
        private let pickerCoordinator: BrowserPickerCoordinator
        private var window: NSWindow?

        init(
            configuration: DevelopmentUIConfiguration,
            dependencies: AppDependencies,
            clipboardURLSnapshotStore: ClipboardURLSnapshotStore,
            onboardingCoordinator: OnboardingWindowCoordinator,
            pickerCoordinator: BrowserPickerCoordinator
        ) {
            self.configuration = configuration
            self.dependencies = dependencies
            self.clipboardURLSnapshotStore = clipboardURLSnapshotStore
            self.onboardingCoordinator = onboardingCoordinator
            self.pickerCoordinator = if configuration.surface == .menu {
                BrowserPickerCoordinator(
                    dependencies: dependencies,
                    menuActionScheduler: DeferredMainQueueActionScheduler()
                )
            } else {
                pickerCoordinator
            }
        }

        func present() {
            if let window {
                NSApplication.shared.activate()
                window.makeKeyAndOrderFront(nil)
                return
            }

            let window = NSWindow(
                contentRect: NSRect(
                    origin: .zero,
                    size: contentSize
                ),
                styleMask: [
                    .titled,
                    .closable,
                    .miniaturizable,
                    .resizable,
                ],
                backing: .buffered,
                defer: false
            )
            let hostingController = NSHostingController(
                rootView: DevelopmentUIReviewView(
                    configuration: configuration,
                    dependencies: dependencies,
                    clipboardURLSnapshotStore: clipboardURLSnapshotStore,
                    onboardingCoordinator: onboardingCoordinator,
                    pickerCoordinator: pickerCoordinator
                )
            )
            hostingController.sizingOptions = []
            window.contentViewController = hostingController
            window.setContentSize(
                contentSize
            )
            window.delegate = self
            window.isReleasedWhenClosed = false
            window.minSize = contentSize
            window.title = configuration.windowTitle
            window.center()

            self.window = window
            NSApplication.shared.activate()
            window.makeKeyAndOrderFront(nil)
        }

        func windowWillClose(
            _: Notification
        ) {
            window = nil
        }

        private var contentSize: NSSize {
            switch configuration.surface {
            case .settings:
                let usesRecentRoutesSize = [
                    DevelopmentUIState.recentRoutes,
                    .recentRoutesEmpty,
                ].contains(configuration.state)
                if usesRecentRoutesSize {
                    return NSSize(
                        width: 620,
                        height: 560
                    )
                }

                return NSSize(
                    width: 620,
                    height: 640
                )
            case .onboarding:
                return NSSize(
                    width: 520,
                    height: 360
                )
            case .picker:
                let store = DevelopmentUIFixtures.pickerStore(
                    for: configuration.state,
                    pickerShortcuts: dependencies.preferencesStore.pickerShortcuts,
                    pickerPreferences: dependencies.preferencesStore.pickerPreferences
                )
                let layout = BrowserPickerLayout(
                    preferences: store.pickerPreferences,
                    targetCount: store.targets.count,
                    includesRememberFooter: store.canRememberSelection
                )
                return NSSize(
                    width: layout.width,
                    height: layout.height + 56
                )
            case .menu:
                return NSSize(
                    width: 300,
                    height: 320
                )
            case .screenURLs:
                return NSSize(
                    width: 460,
                    height: 430
                )
            }
        }
    }
#endif
