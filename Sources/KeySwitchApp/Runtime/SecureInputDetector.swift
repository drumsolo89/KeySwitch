@preconcurrency import ApplicationServices
import Carbon
import KeySwitchCore

@MainActor
struct SecureInputDetector {
    private let policy = SecureInputPolicy()

    func isSecureInputActive() -> Bool {
        let attributes = focusedElementAttributes()
        return policy.isSecure(
            secureEventInputEnabled: IsSecureEventInputEnabled(),
            role: attributes.role,
            subrole: attributes.subrole
        )
    }

    func focusedElementAttributes() -> (role: String?, subrole: String?) {
        let systemWide = AXUIElementCreateSystemWide()
        var focusedValue: CFTypeRef?
        guard AXUIElementCopyAttributeValue(
            systemWide,
            kAXFocusedUIElementAttribute as CFString,
            &focusedValue
        ) == .success,
        let focusedValue,
        CFGetTypeID(focusedValue) == AXUIElementGetTypeID() else {
            return (nil, nil)
        }

        let focused = unsafeDowncast(focusedValue, to: AXUIElement.self)
        return (
            copyString(focused, attribute: kAXRoleAttribute),
            copyString(focused, attribute: kAXSubroleAttribute)
        )
    }

    private func copyString(
        _ element: AXUIElement,
        attribute: String
    ) -> String? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(
            element,
            attribute as CFString,
            &value
        ) == .success else {
            return nil
        }
        return value as? String
    }
}
