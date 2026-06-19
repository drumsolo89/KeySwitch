import Testing
import Foundation
import KeySwitchCore
@testable import KeySwitchApp

@Test @MainActor
func switchesBetweenInstalledEnglishAndRussianLayouts() {
    let controller = InputSourceController()
    let original = controller.currentLayout()

    #expect(controller.select(.en))
    #expect(waitForLayout(.en, controller: controller))
    #expect(controller.select(.ru))
    #expect(waitForLayout(.ru, controller: controller))

    if let original {
        #expect(controller.select(original))
        #expect(waitForLayout(original, controller: controller))
    }
}

@MainActor
private func waitForLayout(
    _ expected: KeyboardLayout,
    controller: InputSourceController
) -> Bool {
    let deadline = Date().addingTimeInterval(0.5)
    while Date() < deadline {
        if controller.currentLayout() == expected {
            return true
        }
        RunLoop.current.run(until: Date().addingTimeInterval(0.02))
    }
    return controller.currentLayout() == expected
}
