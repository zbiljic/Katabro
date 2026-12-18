import AppKit
import KatabroCore

@MainActor
struct AppDependencies {
    let browserDiscovery: any BrowserDiscovering
    let browserLauncher: any BrowserLaunching
    let defaultBrowserClient: DefaultBrowserClient
    let errorPresenter: any RoutingErrorPresenting
    let loginItemClient: LoginItemClient
    let routingDecisionClient: RoutingDecisionClient
    let routingDecisionLogStore: RoutingDecisionLogStore
    var browserProfileStore = BrowserProfileStore()
    let preferencesStore: PreferencesStore
    var clipboardURLClient = ClipboardURLClient.live
    var readClipboardText: () -> String? = { nil }
    var openServiceShortcutSettings: () -> Bool = { false }
    var settingsNavigationStore = SettingsNavigationStore()
    var configurationFolderClient = ConfigurationFolderClient.live
    var userScriptBridge = UserScriptBridge(
        initialInstallationState: .missing
    )
    var allowsSystemProfileConfiguration = true
    var screenCaptureClient = ScreenCaptureClient.inert
    var visionURLRecognitionClient = VisionURLRecognitionClient.unavailable
    var globalHotKeyRegistrar: any GlobalHotKeyRegistering = InertGlobalHotKeyRegistrar()
    var globalShortcutDefaults: UserDefaults = .standard

    var searchSettings = SearchSettings(defaults: {
        guard let defaults = UserDefaults(suiteName: "Katabro.Search.Inert.\(UUID().uuidString)") else {
            fatalError("Could not create isolated search defaults")
        }
        return defaults
    }())

    static let live: Self = {
        let userScriptBridge = UserScriptBridge()

        return Self(
            browserDiscovery: WorkspaceBrowserDiscovery(
                policy: RoutingPolicy(
                    appBundleIdentifier: AppMetadata.bundleIdentifier
                )
            ),
            browserLauncher: WorkspaceBrowserLauncher(
                userScriptBridge: userScriptBridge
            ),
            defaultBrowserClient: .live(),
            errorPresenter: AlertRoutingErrorPresenter(),
            loginItemClient: .live(),
            routingDecisionClient: .exactHostRules,
            routingDecisionLogStore: RoutingDecisionLogStore(),
            browserProfileStore: .live(),
            preferencesStore: .live(),
            readClipboardText: { NSPasteboard.general.pasteboardItems?.first?.string(forType: .string) },
            openServiceShortcutSettings: {
                guard
                    let url =
                    URL(string: "x-apple.systempreferences:com.apple.preference.keyboard?Shortcuts_Services")
                else {
                    return false
                }
                return NSWorkspace.shared.open(url)
            },
            userScriptBridge: userScriptBridge,
            screenCaptureClient: .live,
            visionURLRecognitionClient: .live,
            globalHotKeyRegistrar: GlobalHotKeyRegistrar(),
            globalShortcutDefaults: .standard,
            searchSettings: SearchSettings()
        )
    }()
}
