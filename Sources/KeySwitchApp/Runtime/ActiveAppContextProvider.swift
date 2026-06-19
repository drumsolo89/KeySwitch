import AppKit
import KeySwitchCore

@MainActor
struct ActiveAppContextProvider {
    private let secureInputDetector = SecureInputDetector()

    func currentContext() -> InputContext {
        let app = NSWorkspace.shared.frontmostApplication
        let attributes = secureInputDetector.focusedElementAttributes()
        return InputContext(
            activeBundleId: app?.bundleIdentifier,
            activeAppName: app?.localizedName,
            secureInputActive: secureInputDetector.isSecureInputActive(),
            fieldKind: attributes.subrole ?? attributes.role
        )
    }
}
