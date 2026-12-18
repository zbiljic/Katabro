import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    static let clipboardShortcutEnabledKey = "clipboardURL.globalShortcutEnabled.v1"
    static let clipboardShortcutKey = "clipboardURL.globalShortcut.v1"
    static let clipboardSearchShortcutEnabledKey = "clipboardSearch.globalShortcutEnabled.v1"
    static let clipboardSearchShortcutKey = "clipboardSearch.globalShortcut.v1"
    static let clipboardSearchShortcutConfiguration = GlobalShortcutSettings.Configuration(
        identifier: .searchClipboard,
        enabledKey: clipboardSearchShortcutEnabledKey,
        shortcutKey: clipboardSearchShortcutKey,
        defaultShortcut: .searchClipboardDefault,
        registrationAllowed: true
    )
    static let menuBarShortcutEnabledKey = "menuBar.globalShortcutEnabled.v1"
    static let menuBarShortcutKey = "menuBar.globalShortcut.v1"

    let dependencies: AppDependencies
    let menuBarPresentationState: MenuBarPresentationState

    #if DEBUG
        let developmentUIConfiguration: DevelopmentUIConfiguration?

        private lazy var developmentUIWindowCoordinator = developmentUIConfiguration.map {
            DevelopmentUIWindowCoordinator(
                configuration: $0,
                dependencies: dependencies,
                clipboardURLSnapshotStore: clipboardURLSnapshotStore,
                onboardingCoordinator: onboardingCoordinator,
                pickerCoordinator: pickerCoordinator
            )
        }
    #endif

    lazy var selectedTextSearchService = SelectedTextSearchService(
        settings: { [dependencies] in dependencies.searchSettings },
        route: { [weak self] request in self?.pickerCoordinator.route(request) },
        presentError: { [dependencies] error in dependencies.errorPresenter.present(error) }
    )

    lazy var pickerCoordinator = BrowserPickerCoordinator(
        dependencies: dependencies
    )

    lazy var screenURLCaptureCoordinator = ScreenURLCaptureCoordinator(
        dependencies: dependencies,
        pickerCoordinator: pickerCoordinator
    )

    lazy var screenURLCaptureSettings = ScreenURLCaptureSettings(
        defaults: dependencies.globalShortcutDefaults,
        registrar: dependencies.globalHotKeyRegistrar,
        screenCaptureClient: dependencies.screenCaptureClient,
        isCaptureAvailable: dependencies.visionURLRecognitionClient.isAvailable(),
        onCaptureDisabled: { [weak self] in
            self?.screenURLCaptureCoordinator.cancel()
        },
        onShortcut: { [weak self] in
            self?.screenURLCaptureCoordinator.capture()
        }
    )

    lazy var clipboardURLSnapshotStore = ClipboardURLSnapshotStore(
        clipboardURLClient: dependencies.clipboardURLClient
    )

    lazy var clipboardURLShortcutSettings = GlobalShortcutSettings(
        configuration: .init(
            identifier: .openURLFromClipboard,
            enabledKey: Self.clipboardShortcutEnabledKey,
            shortcutKey: Self.clipboardShortcutKey,
            defaultShortcut: .openURLFromClipboardDefault,
            registrationAllowed: true
        ),
        defaults: dependencies.globalShortcutDefaults,
        registrar: dependencies.globalHotKeyRegistrar
    ) { [weak self] _ in
        self?.openClipboardURL()
    }

    lazy var clipboardSearchShortcutSettings = GlobalShortcutSettings(
        configuration: Self.clipboardSearchShortcutConfiguration,
        defaults: dependencies.globalShortcutDefaults,
        registrar: dependencies.globalHotKeyRegistrar
    ) { [weak self] in self?.searchClipboard() }

    lazy var menuBarShortcutSettings = GlobalShortcutSettings(
        configuration: .init(
            identifier: .showKatabroMenu,
            enabledKey: Self.menuBarShortcutEnabledKey,
            shortcutKey: Self.menuBarShortcutKey,
            defaultShortcut: .showKatabroMenuDefault,
            registrationAllowed: true
        ),
        defaults: dependencies.globalShortcutDefaults,
        registrar: dependencies.globalHotKeyRegistrar
    ) { [weak self] invocation in
        self?.menuBarPresentationState.toggle(eventTime: invocation.eventTime)
    }

    lazy var onboardingCoordinator = OnboardingWindowCoordinator(
        defaultBrowserClient: dependencies.defaultBrowserClient,
        preferencesStore: dependencies.preferencesStore,
        clipboardURLShortcutSettings: clipboardURLShortcutSettings
    )

    override convenience init() {
        #if DEBUG
            let configuration = DevelopmentUIConfiguration.current()
            self.init(
                dependencies: configuration.map {
                    DevelopmentUIFixtures.dependencies(
                        for: $0.state,
                        preferencesSuite: $0.preferencesSuite,
                        resetsPreferences: $0.resetsPreferences
                    )
                } ?? .live,
                developmentUIConfiguration: configuration
            )
        #else
            self.init(
                dependencies: .live
            )
        #endif
    }

    init(
        dependencies: AppDependencies,
        menuBarPresentationState: MenuBarPresentationState = MenuBarPresentationState()
    ) {
        self.dependencies = dependencies
        self.menuBarPresentationState = menuBarPresentationState
        #if DEBUG
            developmentUIConfiguration = nil
        #endif
        super.init()
    }

    #if DEBUG
        init(
            dependencies: AppDependencies,
            developmentUIConfiguration: DevelopmentUIConfiguration?,
            menuBarPresentationState: MenuBarPresentationState = MenuBarPresentationState()
        ) {
            self.dependencies = dependencies
            self.developmentUIConfiguration = developmentUIConfiguration
            self.menuBarPresentationState = menuBarPresentationState
            super.init()
        }
    #endif

    func applicationDidFinishLaunching(
        _: Notification
    ) {
        clipboardURLSnapshotStore.startMonitoring()

        #if DEBUG
            if let developmentUIWindowCoordinator {
                developmentUIWindowCoordinator.present()
                return
            }
        #endif
        screenURLCaptureSettings.start()
        clipboardURLShortcutSettings.start()
        menuBarShortcutSettings.start()
        clipboardSearchShortcutSettings.start()
        onboardingCoordinator.presentIfNeeded()
        NSApplication.shared.servicesProvider = selectedTextSearchService
    }

    func applicationWillTerminate(
        _: Notification
    ) {
        if (NSApplication.shared.servicesProvider as AnyObject?) === selectedTextSearchService {
            NSApplication.shared.servicesProvider = nil
        }
        clipboardURLSnapshotStore.stopMonitoring()
        screenURLCaptureSettings.unregister()
        clipboardURLShortcutSettings.unregister()
        clipboardSearchShortcutSettings.unregister()
        menuBarShortcutSettings.unregister()
        menuBarPresentationState.disconnect()
        dependencies.routingDecisionLogStore.clear()
    }

    func applicationDidBecomeActive(
        _: Notification
    ) {
        dependencies.defaultBrowserClient.refresh()
        dependencies.loginItemClient.refresh()
        dependencies.preferencesStore.refreshActiveSync()
        screenURLCaptureSettings.refreshScreenCaptureAuthorization()
    }

    func application(
        _: NSApplication,
        open urls: [URL]
    ) {
        pickerCoordinator.handle(urls)
    }

    func openClipboardURL() {
        clipboardURLSnapshotStore.refresh()
        pickerCoordinator.openClipboardURL(clipboardURLSnapshotStore.url)
    }

    func searchClipboard() {
        selectedTextSearchService.search(dependencies.readClipboardText(), source: .clipboardSearch)
    }
}
