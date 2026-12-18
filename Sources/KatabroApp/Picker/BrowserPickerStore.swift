import KatabroCore
import Observation
import SwiftUI

@MainActor
@Observable
final class BrowserPickerStore {
    let allowsRememberingSelection: Bool
    let destination: IncomingURL
    let targets: [BrowserLaunchTarget]
    let pickerShortcuts: [String: PickerShortcut]
    let pickerPreferences: BrowserPickerPreferences
    private(set) var selectedIndex: Int?
    private(set) var isRememberingSelection = false

    var canRememberSelection: Bool {
        allowsRememberingSelection && !targets.isEmpty
            && pickerPreferences.showsRememberChoice
            && (destination.scheme == .http || destination.scheme == .https)
    }

    var browsers: [BrowserApplication] {
        targets.map(\.browser)
    }

    var selectedBrowser: BrowserApplication? {
        selectedTarget?.browser
    }

    var selectedTarget: BrowserLaunchTarget? {
        guard let selectedIndex else {
            return nil
        }

        return targets[selectedIndex]
    }

    init(
        destination: IncomingURL,
        targets: [BrowserLaunchTarget],
        pickerShortcuts: [String: PickerShortcut] = [:],
        pickerPreferences: BrowserPickerPreferences = BrowserPickerPreferences(),
        allowsRememberingSelection: Bool = true
    ) {
        self.allowsRememberingSelection = allowsRememberingSelection
        self.destination = destination
        self.targets = targets
        self.pickerShortcuts = pickerShortcuts
        self.pickerPreferences = pickerPreferences
        selectedIndex = targets.isEmpty ? nil : 0
    }

    convenience init(
        destination: IncomingURL,
        browsers: [BrowserApplication],
        pickerShortcuts: [String: PickerShortcut] = [:],
        pickerPreferences: BrowserPickerPreferences = BrowserPickerPreferences()
    ) {
        self.init(
            destination: destination,
            targets: browsers.map {
                BrowserLaunchTarget(
                    browser: $0,
                    kind: .standard
                )
            },
            pickerShortcuts: pickerShortcuts,
            pickerPreferences: pickerPreferences
        )
    }

    func pickerShortcut(
        for target: BrowserLaunchTarget
    ) -> PickerShortcut? {
        pickerShortcuts[target.id]
    }

    func setRememberingSelection(
        _ isRemembering: Bool
    ) {
        isRememberingSelection = canRememberSelection && isRemembering
    }

    func toggleRememberingSelection() {
        setRememberingSelection(!isRememberingSelection)
    }

    var effectiveRememberingSelection: Bool {
        canRememberSelection && isRememberingSelection
    }

    func target(
        forPickerShortcutInput input: String,
        modifiers: EventModifiers
    ) -> BrowserLaunchTarget? {
        guard modifiers.isDisjoint(with: [.command, .option, .control]) else {
            return nil
        }

        if input.utf8.count == 1, let digit = input.utf8.first, (49 ... 57).contains(digit) {
            guard !modifiers.contains(.shift) else { return nil }
            let index = Int(digit - 49)
            return targets.indices.contains(index) ? targets[index] : nil
        }

        guard let shortcut = PickerShortcut(input) else { return nil }

        return targets.first {
            pickerShortcut(for: $0) == shortcut
        }
    }

    func browser(
        forPickerShortcutInput input: String,
        modifiers: EventModifiers
    ) -> BrowserApplication? {
        target(
            forPickerShortcutInput: input,
            modifiers: modifiers
        )?.browser
    }

    func select(
        index: Int
    ) {
        guard targets.indices.contains(index) else {
            return
        }

        selectedIndex = index
    }

    func moveSelection(
        by offset: Int
    ) {
        guard !targets.isEmpty else {
            selectedIndex = nil
            return
        }

        guard let selectedIndex else {
            selectedIndex = offset < 0 ? targets.index(before: targets.endIndex) : targets.startIndex
            return
        }

        let count = targets.count
        self.selectedIndex = (selectedIndex + offset % count + count) % count
    }
}
