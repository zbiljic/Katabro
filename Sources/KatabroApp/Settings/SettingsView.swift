import SwiftUI

struct SettingsView: View {
    let searchSettings: SearchSettings
    let browserDiscovery: any BrowserDiscovering
    let browserProfileStore: BrowserProfileStore
    let defaultBrowserClient: DefaultBrowserClient
    let loginItemClient: LoginItemClient
    let menuBarShortcutSettings: GlobalShortcutSettings
    let clipboardURLShortcutSettings: GlobalShortcutSettings
    let clipboardSearchShortcutSettings: GlobalShortcutSettings
    let openServiceShortcutSettings: () -> Bool
    let screenURLCaptureSettings: ScreenURLCaptureSettings
    let screenCaptureClient: ScreenCaptureClient
    let visionURLRecognitionClient: VisionURLRecognitionClient
    let preferencesStore: PreferencesStore
    let routingDecisionLogStore: RoutingDecisionLogStore
    let navigationStore: SettingsNavigationStore
    let configurationFolderClient: ConfigurationFolderClient
    let userScriptBridge: UserScriptBridge
    let allowsSystemProfileConfiguration: Bool
    let onPreviewPicker: () -> Void

    init(
        searchSettings: SearchSettings,
        browserDiscovery: any BrowserDiscovering,
        browserProfileStore: BrowserProfileStore,
        defaultBrowserClient: DefaultBrowserClient,
        loginItemClient: LoginItemClient,
        menuBarShortcutSettings: GlobalShortcutSettings,
        clipboardURLShortcutSettings: GlobalShortcutSettings,
        clipboardSearchShortcutSettings: GlobalShortcutSettings,
        openServiceShortcutSettings: @escaping () -> Bool,
        screenURLCaptureSettings: ScreenURLCaptureSettings,
        screenCaptureClient: ScreenCaptureClient,
        visionURLRecognitionClient: VisionURLRecognitionClient,
        preferencesStore: PreferencesStore,
        routingDecisionLogStore: RoutingDecisionLogStore,
        navigationStore: SettingsNavigationStore = SettingsNavigationStore(),
        configurationFolderClient: ConfigurationFolderClient = .live,
        userScriptBridge: UserScriptBridge,
        allowsSystemProfileConfiguration: Bool = true,
        onPreviewPicker: @escaping () -> Void
    ) {
        self.searchSettings = searchSettings
        self.browserDiscovery = browserDiscovery
        self.browserProfileStore = browserProfileStore
        self.defaultBrowserClient = defaultBrowserClient
        self.loginItemClient = loginItemClient
        self.menuBarShortcutSettings = menuBarShortcutSettings
        self.clipboardURLShortcutSettings = clipboardURLShortcutSettings
        self.clipboardSearchShortcutSettings = clipboardSearchShortcutSettings
        self.openServiceShortcutSettings = openServiceShortcutSettings
        self.screenURLCaptureSettings = screenURLCaptureSettings
        self.screenCaptureClient = screenCaptureClient
        self.visionURLRecognitionClient = visionURLRecognitionClient
        self.preferencesStore = preferencesStore
        self.routingDecisionLogStore = routingDecisionLogStore
        self.navigationStore = navigationStore
        self.configurationFolderClient = configurationFolderClient
        self.userScriptBridge = userScriptBridge
        self.allowsSystemProfileConfiguration = allowsSystemProfileConfiguration
        self.onPreviewPicker = onPreviewPicker
    }

    var body: some View {
        @Bindable var navigationStore = navigationStore

        TabView(selection: $navigationStore.selectedPane) {
            GeneralSettingsView(
                defaultBrowserClient: defaultBrowserClient,
                loginItemClient: loginItemClient,
                menuBarShortcutSettings: menuBarShortcutSettings,
                clipboardURLShortcutSettings: clipboardURLShortcutSettings,
                screenURLCaptureSettings: screenURLCaptureSettings,
                screenCaptureClient: screenCaptureClient,
                visionURLRecognitionClient: visionURLRecognitionClient,
                preferencesStore: preferencesStore,
                configurationFolderClient: configurationFolderClient
            )
            .tabItem {
                Label(
                    SettingsPane.general.displayName,
                    systemImage: SettingsPane.general.systemImage
                )
                .accessibilityIdentifier(
                    AccessibilityIdentifier.settingsGeneralPane
                )
            }
            .tag(SettingsPane.general)

            BrowsersSettingsView(
                browserDiscovery: browserDiscovery,
                browserProfileStore: browserProfileStore,
                preferencesStore: preferencesStore,
                userScriptBridge: userScriptBridge,
                allowsSystemProfileConfiguration: allowsSystemProfileConfiguration
            )
            .tabItem {
                Label(
                    SettingsPane.browsers.displayName,
                    systemImage: SettingsPane.browsers.systemImage
                )
                .accessibilityIdentifier(
                    AccessibilityIdentifier.settingsBrowsersPane
                )
            }
            .tag(SettingsPane.browsers)

            PickerSettingsView(
                preferencesStore: preferencesStore,
                onPreviewPicker: onPreviewPicker
            )
            .tabItem {
                Label(
                    SettingsPane.picker.displayName,
                    systemImage: SettingsPane.picker.systemImage
                )
                .accessibilityIdentifier(AccessibilityIdentifier.settingsPickerPane)
            }
            .tag(SettingsPane.picker)

            SearchSettingsView(
                settings: searchSettings,
                clipboardShortcutSettings: clipboardSearchShortcutSettings,
                openServiceShortcutSettings: openServiceShortcutSettings
            )
            .tabItem {
                Label(SettingsPane.search.displayName, systemImage: SettingsPane.search.systemImage)
                    .accessibilityIdentifier(AccessibilityIdentifier.settingsSearchPane)
            }
            .tag(SettingsPane.search)

            RulesSettingsView(
                preferencesStore: preferencesStore,
                routingDecisionLogStore: routingDecisionLogStore
            )
            .tabItem {
                Label(
                    SettingsPane.rules.displayName,
                    systemImage: SettingsPane.rules.systemImage
                )
                .accessibilityIdentifier(
                    AccessibilityIdentifier.settingsRulesPane
                )
            }
            .tag(SettingsPane.rules)

            AboutSettingsView()
                .tabItem {
                    Label(
                        SettingsPane.about.displayName,
                        systemImage: SettingsPane.about.systemImage
                    )
                    .accessibilityIdentifier(
                        AccessibilityIdentifier.settingsAboutPane
                    )
                }
                .tag(SettingsPane.about)
        }
        // Keep the settings panes out of the native toolbar overflow menu.
        .frame(
            minWidth: 620,
            minHeight: 560
        )
    }
}
