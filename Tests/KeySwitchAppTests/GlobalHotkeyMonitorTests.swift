import CoreGraphics
import KeySwitchCore
import Testing
@testable import KeySwitchApp

@Test @MainActor
func modifierTapWithoutRegisteredShortcutIsStillDetected() {
    let monitor = GlobalHotkeyMonitor()
    var detections: [HotkeyDetection] = []
    monitor.onDetection = { detections.append($0) }

    monitor.handle(
        type: .flagsChanged,
        flags: .maskControl,
        characters: nil,
        keyCode: nil
    )
    monitor.handle(
        type: .flagsChanged,
        flags: [],
        characters: nil,
        keyCode: nil
    )

    #expect(detections.count == 1)
    #expect(detections.first?.modifier == .control)
}

@Test @MainActor
func registeredShortcutCancelsModifierTapAlreadyInProgress() {
    let monitor = GlobalHotkeyMonitor()
    var detections: [HotkeyDetection] = []
    monitor.onDetection = { detections.append($0) }

    monitor.handle(
        type: .flagsChanged,
        flags: .maskControl,
        characters: nil,
        keyCode: nil
    )
    monitor.suppressModifierTapForRegisteredShortcut()
    monitor.handle(
        type: .flagsChanged,
        flags: [],
        characters: nil,
        keyCode: nil
    )

    #expect(detections.isEmpty)
}

@Test @MainActor
func registeredShortcutSuppressionHandlesDelayedModifierEvents() {
    let monitor = GlobalHotkeyMonitor()
    var detections: [HotkeyDetection] = []
    monitor.onDetection = { detections.append($0) }

    monitor.suppressModifierTapForRegisteredShortcut()
    monitor.handle(
        type: .flagsChanged,
        flags: .maskControl,
        characters: nil,
        keyCode: nil
    )
    monitor.handle(
        type: .flagsChanged,
        flags: [],
        characters: nil,
        keyCode: nil
    )

    #expect(detections.isEmpty)
}
