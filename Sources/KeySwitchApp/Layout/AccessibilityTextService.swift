@preconcurrency import ApplicationServices
import Foundation
import KeySwitchCore

struct FocusedTextTarget {
    let element: AXUIElement
    let resolved: ResolvedTextTarget
    let fullText: String
}

@MainActor
struct AccessibilityTextService {
    private let resolver = TextContextResolver()

    func focusedTarget() -> FocusedTextTarget? {
        let systemWide = AXUIElementCreateSystemWide()
        guard let element = copyElement(
            from: systemWide,
            attribute: kAXFocusedUIElementAttribute
        ),
        let value = copyString(from: element, attribute: kAXValueAttribute),
        let selection = copyRange(from: element, attribute: kAXSelectedTextRangeAttribute),
        let resolved = resolver.resolve(
            text: value,
            selection: TextRange(location: selection.location, length: selection.length)
        ) else {
            return nil
        }

        return FocusedTextTarget(element: element, resolved: resolved, fullText: value)
    }

    func focusedElementSupportsSelectionCapture() -> Bool {
        let systemWide = AXUIElementCreateSystemWide()
        guard let element = copyElement(
            from: systemWide,
            attribute: kAXFocusedUIElementAttribute
        ) else {
            return false
        }

        let role = copyString(from: element, attribute: kAXRoleAttribute)
        let textRoles = [
            kAXTextFieldRole as String,
            kAXTextAreaRole as String,
            kAXComboBoxRole as String
        ]
        if let role, textRoles.contains(role) {
            return true
        }

        var names: CFArray?
        guard AXUIElementCopyAttributeNames(element, &names) == .success,
              let attributes = names as? [String] else {
            return false
        }
        return attributes.contains(kAXSelectedTextAttribute as String)
            && attributes.contains(kAXSelectedTextRangeAttribute as String)
    }

    func replace(_ target: FocusedTextTarget, with text: String) -> Bool {
        guard select(target) else {
            return false
        }
        guard AXUIElementSetAttributeValue(
            target.element,
            kAXSelectedTextAttribute as CFString,
            text as CFString
        ) == .success else {
            return false
        }

        Thread.sleep(forTimeInterval: 0.08)
        return replacementWasApplied(target, replacement: text)
    }

    func replacementWasApplied(
        _ target: FocusedTextTarget,
        replacement: String
    ) -> Bool {
        let expected = (target.fullText as NSString).replacingCharacters(
            in: NSRange(
                location: target.resolved.range.location,
                length: target.resolved.range.length
            ),
            with: replacement
        )
        return copyString(from: target.element, attribute: kAXValueAttribute) == expected
    }

    func select(_ target: FocusedTextTarget) -> Bool {
        var range = CFRange(
            location: target.resolved.range.location,
            length: target.resolved.range.length
        )
        guard let value = AXValueCreate(.cfRange, &range) else {
            return false
        }
        return AXUIElementSetAttributeValue(
            target.element,
            kAXSelectedTextRangeAttribute as CFString,
            value
        ) == .success
    }

    func targetAfterReplacement(
        _ target: FocusedTextTarget,
        replacement: String
    ) -> FocusedTextTarget {
        let range = NSRange(
            location: target.resolved.range.location,
            length: target.resolved.range.length
        )
        let updatedFullText = (target.fullText as NSString)
            .replacingCharacters(in: range, with: replacement)
        return FocusedTextTarget(
            element: target.element,
            resolved: ResolvedTextTarget(
                kind: target.resolved.kind,
                range: TextRange(
                    location: target.resolved.range.location,
                    length: (replacement as NSString).length
                ),
                text: replacement
            ),
            fullText: updatedFullText
        )
    }

    private func copyElement(
        from element: AXUIElement,
        attribute: String
    ) -> AXUIElement? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(
            element,
            attribute as CFString,
            &value
        ) == .success,
        let value,
        CFGetTypeID(value) == AXUIElementGetTypeID() else {
            return nil
        }
        return unsafeDowncast(value, to: AXUIElement.self)
    }

    private func copyString(
        from element: AXUIElement,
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

    private func copyRange(
        from element: AXUIElement,
        attribute: String
    ) -> CFRange? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(
            element,
            attribute as CFString,
            &value
        ) == .success,
        let value,
        CFGetTypeID(value) == AXValueGetTypeID() else {
            return nil
        }

        var range = CFRange()
        guard AXValueGetValue(
            unsafeDowncast(value, to: AXValue.self),
            .cfRange,
            &range
        ) else {
            return nil
        }
        return range
    }
}
