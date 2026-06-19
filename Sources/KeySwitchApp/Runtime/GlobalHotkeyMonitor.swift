import AppKit
import CoreGraphics
import Foundation
import KeySwitchCore

let keySwitchSyntheticEventMarker: Int64 = 0x4B535749544348

@MainActor
final class GlobalHotkeyMonitor: ObservableObject {
    @Published private(set) var isRunning = false
    @Published private(set) var lastDetection: HotkeyDetection?
    @Published private(set) var lastError: String?
    @Published private(set) var wordBufferSnapshot = WordBufferSnapshot()
    var onDetection: ((HotkeyDetection) -> Void)?

    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var previousFlags: CGEventFlags = []
    private var triggerModifier: ModifierKey = .control
    private var modifierTapDetector = ModifierTapDetector(target: .control)
    private var suppressModifierTapUntilMilliseconds = 0
    private var wordBuffer = WordBuffer()
    private var wordBufferBundleIdentifier: String?
    private let secureInputDetector = SecureInputDetector()

    func setTriggerModifier(_ modifier: ModifierKey) {
        guard triggerModifier != modifier else {
            return
        }
        triggerModifier = modifier
        modifierTapDetector = ModifierTapDetector(target: modifier)
        previousFlags = []
    }

    func start() {
        guard eventTap == nil else {
            return
        }

        let mask = CGEventMask(
            (1 << CGEventType.flagsChanged.rawValue) |
            (1 << CGEventType.keyDown.rawValue)
        )

        let pointer = Unmanaged.passUnretained(self).toOpaque()
        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .listenOnly,
            eventsOfInterest: mask,
            callback: globalHotkeyCallback,
            userInfo: pointer
        ) else {
            lastError = "Не удалось создать CGEventTap. Проверьте Input Monitoring."
            isRunning = false
            return
        }

        guard let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0) else {
            CFMachPortInvalidate(tap)
            lastError = "Не удалось подключить CGEventTap к RunLoop."
            isRunning = false
            return
        }

        CFRunLoopAddSource(CFRunLoopGetCurrent(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)

        eventTap = tap
        runLoopSource = source
        lastError = nil
        isRunning = true
    }

    func stop() {
        if let runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetCurrent(), runLoopSource, .commonModes)
        }
        if let eventTap {
            CFMachPortInvalidate(eventTap)
        }
        eventTap = nil
        runLoopSource = nil
        isRunning = false
    }

    func replaceCurrentWord(with word: String) {
        wordBuffer.replaceCurrentWord(with: word)
        wordBufferSnapshot = wordBuffer.snapshot()
    }

    func replaceCompletedWord(with word: String) {
        wordBuffer.replaceCompletedWord(with: word)
        wordBufferSnapshot = wordBuffer.snapshot()
    }

    func resetWordBuffer() {
        wordBuffer.reset()
        wordBufferSnapshot = wordBuffer.snapshot()
    }

    func suppressModifierTapForRegisteredShortcut(durationMilliseconds: Int = 350) {
        let now = Int(Date().timeIntervalSince1970 * 1000)
        suppressModifierTapUntilMilliseconds = max(
            suppressModifierTapUntilMilliseconds,
            now + durationMilliseconds
        )
        modifierTapDetector = ModifierTapDetector(target: triggerModifier)
    }

    func handle(
        type: CGEventType,
        flags: CGEventFlags,
        characters: String?,
        keyCode: CGKeyCode?
    ) {
        let timestamp = Int(Date().timeIntervalSince1970 * 1000)

        switch type {
        case .flagsChanged:
            handleModifierChange(
                modifier: triggerModifier,
                flag: flag(for: triggerModifier),
                flags: flags,
                timestamp: timestamp
            )
            previousFlags = flags

        case .keyDown:
            if secureInputDetector.isSecureInputActive() {
                wordBuffer.reset()
                wordBufferSnapshot = wordBuffer.snapshot()
                return
            }
            let activeBundleIdentifier = NSWorkspace.shared.frontmostApplication?.bundleIdentifier
            if wordBufferBundleIdentifier != activeBundleIdentifier {
                wordBuffer.reset()
                wordBufferBundleIdentifier = activeBundleIdentifier
            }
            if keyCode == 0x33 {
                wordBuffer.deleteBackward()
                wordBufferSnapshot = wordBuffer.snapshot()
            } else if shouldResetBuffer(keyCode: keyCode, flags: flags) {
                wordBuffer.reset()
                wordBufferSnapshot = wordBuffer.snapshot()
            } else if let characters {
                for character in characters {
                    wordBuffer.ingest(character)
                }
                wordBufferSnapshot = wordBuffer.snapshot()
            }
            if let detection = modifierTapDetector.ingest(
                HotkeyInputEvent(phase: .keyDown, timestampMilliseconds: timestamp)
            ) {
                publish(detection, timestamp: timestamp)
            }

        default:
            break
        }
    }

    private func handleModifierChange(
        modifier: ModifierKey,
        flag: CGEventFlags,
        flags: CGEventFlags,
        timestamp: Int
    ) {
        let wasDown = previousFlags.contains(flag)
        let isDown = flags.contains(flag)

        if modifier == .capsLock, wasDown != isDown {
            let detection = HotkeyDetection(
                modifier: .capsLock,
                durationMilliseconds: 0
            )
            lastDetection = detection
            onDetection?(detection)
            return
        }

        if !wasDown && isDown {
            _ = modifierTapDetector.ingest(
                HotkeyInputEvent(phase: .modifierDown, modifier: modifier, timestampMilliseconds: timestamp)
            )
        } else if wasDown && !isDown {
            if let detection = modifierTapDetector.ingest(
                HotkeyInputEvent(phase: .modifierUp, modifier: modifier, timestampMilliseconds: timestamp)
            ) {
                publish(detection, timestamp: timestamp)
            }
        }
    }

    private func publish(_ detection: HotkeyDetection, timestamp: Int) {
        guard timestamp > suppressModifierTapUntilMilliseconds else {
            return
        }
        lastDetection = detection
        onDetection?(detection)
    }

    private func flag(for modifier: ModifierKey) -> CGEventFlags {
        switch modifier {
        case .control: .maskControl
        case .shift: .maskShift
        case .option: .maskAlternate
        case .command: .maskCommand
        case .capsLock: .maskAlphaShift
        }
    }

    private func shouldResetBuffer(keyCode: CGKeyCode?, flags: CGEventFlags) -> Bool {
        if flags.intersection([.maskCommand, .maskControl, .maskAlternate]).isEmpty == false {
            return true
        }
        guard let keyCode else {
            return false
        }
        return [0x24, 0x30, 0x7B, 0x7C, 0x7D, 0x7E, 0x73, 0x77, 0x74, 0x79].contains(keyCode)
    }
}

private let globalHotkeyCallback: CGEventTapCallBack = { _, type, event, userInfo in
    guard let userInfo else {
        return Unmanaged.passUnretained(event)
    }
    if event.getIntegerValueField(.eventSourceUserData) == keySwitchSyntheticEventMarker {
        return Unmanaged.passUnretained(event)
    }

    let monitor = Unmanaged<GlobalHotkeyMonitor>.fromOpaque(userInfo).takeUnretainedValue()
    let flags = event.flags
    let characters = eventCharacters(event)
    let keyCode = CGKeyCode(event.getIntegerValueField(.keyboardEventKeycode))
    Task { @MainActor in
        monitor.handle(type: type, flags: flags, characters: characters, keyCode: keyCode)
    }

    return Unmanaged.passUnretained(event)
}

private func eventCharacters(_ event: CGEvent) -> String? {
    var length = 0
    var buffer = [UniChar](repeating: 0, count: 8)
    event.keyboardGetUnicodeString(
        maxStringLength: buffer.count,
        actualStringLength: &length,
        unicodeString: &buffer
    )
    guard length > 0 else {
        return nil
    }
    return String(utf16CodeUnits: buffer, count: length)
}
