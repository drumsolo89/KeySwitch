import Carbon
import Foundation
import KeySwitchCore

@MainActor
struct InputSourceController {
    private static var delayedSelection: DispatchWorkItem?

    func select(_ layout: KeyboardLayout) -> Bool {
        guard layout == .en || layout == .ru,
              let source = sources().first(where: { matches($0, layout: layout) }) else {
            return false
        }
        let selected = TISSelectInputSource(source) == noErr
        if selected {
            Self.delayedSelection?.cancel()
            let workItem = DispatchWorkItem {
                _ = TISSelectInputSource(source)
            }
            Self.delayedSelection = workItem
            DispatchQueue.main.asyncAfter(
                deadline: .now() + 0.08,
                execute: workItem
            )
        }
        return selected
    }

    func currentLayout() -> KeyboardLayout? {
        guard let source = TISCopyCurrentKeyboardInputSource()?.takeRetainedValue() else {
            return nil
        }
        if matches(source, layout: .ru) {
            return .ru
        }
        if matches(source, layout: .en) {
            return .en
        }
        return nil
    }

    private func sources() -> [TISInputSource] {
        guard let array = TISCreateInputSourceList(nil, false)?.takeRetainedValue() as? [TISInputSource] else {
            return []
        }
        return array.filter { source in
            let identifier: String? = property(source, key: kTISPropertyInputSourceID)
            let enabled: Bool = property(source, key: kTISPropertyInputSourceIsEnabled) ?? false
            return enabled && (identifier?.contains(".keylayout.") ?? false)
        }
    }

    private func matches(_ source: TISInputSource, layout: KeyboardLayout) -> Bool {
        let identifier: String = property(source, key: kTISPropertyInputSourceID) ?? ""
        let languages: [String] = property(source, key: kTISPropertyInputSourceLanguages) ?? []

        switch layout {
        case .ru:
            return languages.contains(where: { $0 == "ru" || $0.hasPrefix("ru_") })
                || identifier.localizedCaseInsensitiveContains("russian")
        case .en:
            return identifier == "com.apple.keylayout.ABC"
                || identifier == "com.apple.keylayout.US"
                || languages.contains(where: { $0 == "en" || $0.hasPrefix("en_") })
        default:
            return false
        }
    }

    private func property<T>(_ source: TISInputSource, key: CFString) -> T? {
        guard let pointer = TISGetInputSourceProperty(source, key) else {
            return nil
        }
        return Unmanaged<CFTypeRef>.fromOpaque(pointer).takeUnretainedValue() as? T
    }
}
