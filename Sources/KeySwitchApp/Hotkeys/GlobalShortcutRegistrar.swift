import Carbon
import Foundation
import KeySwitchCore

@MainActor
final class GlobalShortcutRegistrar {
    var onShortcut: ((String) -> Void)?
    private(set) var registeredOwnerIds: [String] = []
    private var handlerRef: EventHandlerRef?
    private var registrations: [EventHotKeyRef] = []
    private var ownerIdByNumericId: [UInt32: String] = [:]

    init() {
        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        let pointer = Unmanaged.passUnretained(self).toOpaque()
        InstallEventHandler(
            GetApplicationEventTarget(),
            globalShortcutHandler,
            1,
            &eventType,
            pointer,
            &handlerRef
        )
    }

    func register(
        _ descriptors: [(ownerId: String, descriptor: HotkeyDescriptor)]
    ) -> [String] {
        registrations.forEach { UnregisterEventHotKey($0) }
        registrations.removeAll()
        ownerIdByNumericId.removeAll()
        registeredOwnerIds.removeAll()

        var failedOwnerIds: [String] = []
        for (index, item) in descriptors.enumerated() {
            guard let keyCode = Self.keyCode(for: item.descriptor.key) else {
                failedOwnerIds.append(item.ownerId)
                continue
            }
            let numericId = UInt32(index + 1)
            let hotKeyId = EventHotKeyID(
                signature: OSType(0x4B535749),
                id: numericId
            )
            var reference: EventHotKeyRef?
            let status = RegisterEventHotKey(
                keyCode,
                Self.carbonModifiers(item.descriptor.modifiers),
                hotKeyId,
                GetApplicationEventTarget(),
                0,
                &reference
            )
            guard status == noErr, let reference else {
                failedOwnerIds.append(item.ownerId)
                continue
            }
            registrations.append(reference)
            ownerIdByNumericId[numericId] = item.ownerId
            registeredOwnerIds.append(item.ownerId)
        }
        return failedOwnerIds
    }

    fileprivate func handle(numericId: UInt32) {
        guard let ownerId = ownerIdByNumericId[numericId] else {
            return
        }
        onShortcut?(ownerId)
    }

    private static func carbonModifiers(_ modifiers: [String]) -> UInt32 {
        modifiers.reduce(UInt32(0)) { result, modifier in
            switch modifier.lowercased() {
            case "control": result | UInt32(controlKey)
            case "option": result | UInt32(optionKey)
            case "shift": result | UInt32(shiftKey)
            case "command": result | UInt32(cmdKey)
            default: result
            }
        }
    }

    private static func keyCode(for rawKey: String) -> UInt32? {
        let key = rawKey.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let codes: [String: UInt32] = [
            "a": 0x00, "s": 0x01, "d": 0x02, "f": 0x03, "h": 0x04,
            "g": 0x05, "z": 0x06, "x": 0x07, "c": 0x08, "v": 0x09,
            "b": 0x0B, "q": 0x0C, "w": 0x0D, "e": 0x0E, "r": 0x0F,
            "y": 0x10, "t": 0x11, "1": 0x12, "2": 0x13, "3": 0x14,
            "4": 0x15, "6": 0x16, "5": 0x17, "=": 0x18, "9": 0x19,
            "7": 0x1A, "-": 0x1B, "8": 0x1C, "0": 0x1D, "]": 0x1E,
            "o": 0x1F, "u": 0x20, "[": 0x21, "i": 0x22, "p": 0x23,
            "l": 0x25, "j": 0x26, "'": 0x27, "k": 0x28, ";": 0x29,
            "\\": 0x2A, ",": 0x2B, "/": 0x2C, "n": 0x2D, "m": 0x2E,
            ".": 0x2F, "`": 0x32, "space": 0x31
        ]
        return codes[key]
    }
}

private let globalShortcutHandler: EventHandlerUPP = { _, event, userData in
    guard let event, let userData else {
        return OSStatus(eventNotHandledErr)
    }
    var hotKeyId = EventHotKeyID()
    let status = GetEventParameter(
        event,
        EventParamName(kEventParamDirectObject),
        EventParamType(typeEventHotKeyID),
        nil,
        MemoryLayout<EventHotKeyID>.size,
        nil,
        &hotKeyId
    )
    guard status == noErr else {
        return status
    }
    let registrar = Unmanaged<GlobalShortcutRegistrar>
        .fromOpaque(userData)
        .takeUnretainedValue()
    Task { @MainActor in
        registrar.handle(numericId: hotKeyId.id)
    }
    return noErr
}
