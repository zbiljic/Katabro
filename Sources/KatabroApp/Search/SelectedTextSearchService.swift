import AppKit
import KatabroCore

@MainActor
final class SelectedTextSearchService: NSObject {
    private let settings: () -> SearchSettings
    private let scheduler: any MenuActionScheduling
    private let route: (RoutingRequest) -> Void
    private let presentError: (any Error) -> Void

    init(
        settings: @escaping () -> SearchSettings,
        scheduler: any MenuActionScheduling = MenuTrackingActionScheduler(),
        route: @escaping (RoutingRequest) -> Void,
        presentError: @escaping (any Error) -> Void
    ) {
        self.settings = settings
        self.scheduler = scheduler
        self.route = route
        self.presentError = presentError
    }

    @objc(searchSelectedText:userData:error:)
    func searchSelectedText(
        _ pasteboard: NSPasteboard,
        userData _: String?,
        error errorPointer: AutoreleasingUnsafeMutablePointer<NSString?>
    ) {
        if !search(pasteboard.string(forType: .string), source: .selectedTextSearch) {
            errorPointer.pointee = "Unable to search. Check the selected text and Search Settings." as NSString
        }
    }

    /// Schedules the search, or the error presentation when the text or settings cannot produce a request.
    @discardableResult
    func search(_ text: String?, source: RoutingRequest.Source) -> Bool {
        do {
            let request = try request(for: text, source: source)
            scheduler.schedule { [route] in route(request) }
            return true
        } catch {
            scheduler.schedule { [presentError] in presentError(error) }
            return false
        }
    }

    private func request(for text: String?, source: RoutingRequest.Source) throws -> RoutingRequest {
        guard let text else { throw SearchEngine.ValidationError.query }
        guard let engine = settings().selectedEngine else {
            throw SearchSettings.SettingsError.unavailable
        }
        return try RoutingRequest(destination: engine.destination(for: text), source: source)
    }
}
