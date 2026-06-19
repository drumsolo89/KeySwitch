import AppKit
import CoreGraphics
import KeySwitchCore

enum TextExecutionMode: String, CaseIterable, Identifiable {
    case dryRun
    case keyboardSimulation

    var id: Self { self }

    var title: String {
        switch self {
        case .dryRun: "Dry-run"
        case .keyboardSimulation: "Keyboard simulation"
        }
    }
}

struct TextExecutionResult: Equatable {
    var executed: Bool
    var summary: String
    var undoRecord: UndoRecord?
}

@MainActor
struct TextOperationExecutor {
    private let clipboardGuard = ClipboardGuard()
    private let accessibilityTextService = AccessibilityTextService()

    func execute(
        _ plan: TextOperationPlan,
        target: FocusedTextTarget?,
        targetProcessIdentifier: pid_t?,
        mode: TextExecutionMode,
        liveTextOperationsEnabled: Bool
    ) -> TextExecutionResult {
        switch mode {
        case .dryRun:
            return TextExecutionResult(
                executed: false,
                summary: "Dry-run: \(plan.safeSummary)",
                undoRecord: plan.undoRecord
            )

        case .keyboardSimulation:
            guard liveTextOperationsEnabled else {
                return TextExecutionResult(
                    executed: false,
                    summary: "Blocked live execution: enable live text operations first.",
                    undoRecord: plan.undoRecord
                )
            }
            let strategy: String
            if let target, accessibilityTextService.replace(target, with: plan.insertText) {
                strategy = "accessibility"
            } else {
                let targetAlreadySelected = target.map(accessibilityTextService.select) ?? false
                simulateKeyboard(
                    plan,
                    targetAlreadySelected: targetAlreadySelected,
                    selectionLength: target?.resolved.range.length ?? plan.deleteCharacterCount,
                    targetProcessIdentifier: targetProcessIdentifier
                )
                strategy = targetAlreadySelected ? "selected-paste" : "keyboard-selection-paste"
            }
            if let target, strategy != "accessibility" {
                Thread.sleep(forTimeInterval: 0.25)
                guard accessibilityTextService.replacementWasApplied(
                    target,
                    replacement: plan.insertText
                ) else {
                    return TextExecutionResult(
                        executed: false,
                        summary: "Failed [\(strategy)]: replacement was not confirmed.",
                        undoRecord: nil
                    )
                }
            }
            return TextExecutionResult(
                executed: true,
                summary: "Executed [\(strategy)]: \(plan.safeSummary)",
                undoRecord: plan.undoRecord
            )
        }
    }

    func executeUndo(
        _ undoRecord: UndoRecord,
        target: FocusedTextTarget?,
        targetProcessIdentifier: pid_t?,
        mode: TextExecutionMode,
        liveTextOperationsEnabled: Bool
    ) -> TextExecutionResult {
        switch mode {
        case .dryRun:
            return TextExecutionResult(
                executed: false,
                summary: "Dry-run undo: delete \(undoRecord.deletedCharacterCount), restore \(undoRecord.restoreText.count).",
                undoRecord: nil
            )

        case .keyboardSimulation:
            guard liveTextOperationsEnabled else {
                return TextExecutionResult(
                    executed: false,
                    summary: "Blocked live undo: enable live text operations first.",
                    undoRecord: undoRecord
                )
            }
            if let target,
               accessibilityTextService.replace(target, with: undoRecord.restoreText) {
                return TextExecutionResult(
                    executed: true,
                    summary: "Undo executed [accessibility]: restored \(undoRecord.restoreText.count) chars.",
                    undoRecord: nil
                )
            }
            pasteReplacingPreviousCharacters(
                undoRecord.restoreText,
                characterCount: undoRecord.deletedCharacterCount,
                targetProcessIdentifier: targetProcessIdentifier
            )
            return TextExecutionResult(
                executed: true,
                summary: "Undo executed: restored \(undoRecord.restoreText.count) chars.",
                undoRecord: nil
            )
        }
    }

    func insertText(
        _ text: String,
        insertionMode: SnippetInsertionMode,
        targetProcessIdentifier: pid_t?,
        mode: TextExecutionMode,
        liveTextOperationsEnabled: Bool
    ) -> TextExecutionResult {
        switch mode {
        case .dryRun:
            return TextExecutionResult(
                executed: false,
                summary: "Dry-run: insert snippet with \(text.count) chars.",
                undoRecord: nil
            )
        case .keyboardSimulation:
            guard liveTextOperationsEnabled else {
                return TextExecutionResult(
                    executed: false,
                    summary: "Blocked snippet insertion: live text operations disabled.",
                    undoRecord: nil
                )
            }
            switch insertionMode {
            case .type:
                typeText(text, targetProcessIdentifier: targetProcessIdentifier)
            case .paste, .clipboardFallback:
                clipboardGuard.pasteTemporaryString(text, restoreAfter: 1.0)
                Thread.sleep(forTimeInterval: 0.05)
                postKey(
                    virtualKey: 0x09,
                    flags: .maskCommand,
                    targetProcessIdentifier: targetProcessIdentifier
                )
            }
            return TextExecutionResult(
                executed: true,
                summary: "Inserted snippet with \(text.count) chars using \(insertionMode.rawValue).",
                undoRecord: nil
            )
        }
    }

    private func simulateKeyboard(
        _ plan: TextOperationPlan,
        targetAlreadySelected: Bool,
        selectionLength: Int,
        targetProcessIdentifier: pid_t?
    ) {
        clipboardGuard.pasteTemporaryString(plan.insertText, restoreAfter: 1.0)
        Thread.sleep(forTimeInterval: 0.04)

        if !targetAlreadySelected {
            for _ in 0..<selectionLength {
                postKey(
                    virtualKey: 0x7B,
                    flags: .maskShift,
                    targetProcessIdentifier: targetProcessIdentifier
                )
                Thread.sleep(forTimeInterval: 0.008)
            }
        }

        Thread.sleep(forTimeInterval: 0.04)
        postKey(
            virtualKey: 0x09,
            flags: .maskCommand,
            targetProcessIdentifier: targetProcessIdentifier
        )
    }

    private func pasteReplacingPreviousCharacters(
        _ text: String,
        characterCount: Int,
        targetProcessIdentifier: pid_t?
    ) {
        clipboardGuard.pasteTemporaryString(text, restoreAfter: 1.0)
        Thread.sleep(forTimeInterval: 0.04)
        for _ in 0..<characterCount {
            postKey(
                virtualKey: 0x7B,
                flags: .maskShift,
                targetProcessIdentifier: targetProcessIdentifier
            )
            Thread.sleep(forTimeInterval: 0.008)
        }
        Thread.sleep(forTimeInterval: 0.04)
        postKey(
            virtualKey: 0x09,
            flags: .maskCommand,
            targetProcessIdentifier: targetProcessIdentifier
        )
    }

    private func postKey(
        virtualKey: CGKeyCode,
        flags: CGEventFlags = [],
        targetProcessIdentifier: pid_t?
    ) {
        let source = CGEventSource(stateID: .combinedSessionState)
        let keyDown = CGEvent(keyboardEventSource: source, virtualKey: virtualKey, keyDown: true)
        let keyUp = CGEvent(keyboardEventSource: source, virtualKey: virtualKey, keyDown: false)
        keyDown?.flags = flags
        keyUp?.flags = flags
        keyDown?.setIntegerValueField(.eventSourceUserData, value: keySwitchSyntheticEventMarker)
        keyUp?.setIntegerValueField(.eventSourceUserData, value: keySwitchSyntheticEventMarker)
        if let targetProcessIdentifier {
            keyDown?.postToPid(targetProcessIdentifier)
            keyUp?.postToPid(targetProcessIdentifier)
        } else {
            keyDown?.post(tap: .cghidEventTap)
            keyUp?.post(tap: .cghidEventTap)
        }
    }

    private func typeText(
        _ text: String,
        targetProcessIdentifier: pid_t?
    ) {
        let source = CGEventSource(stateID: .combinedSessionState)
        for character in text {
            let units = Array(String(character).utf16)
            for keyDown in [true, false] {
                guard let event = CGEvent(
                    keyboardEventSource: source,
                    virtualKey: 0,
                    keyDown: keyDown
                ) else {
                    continue
                }
                units.withUnsafeBufferPointer { buffer in
                    event.keyboardSetUnicodeString(
                        stringLength: units.count,
                        unicodeString: buffer.baseAddress!
                    )
                }
                event.setIntegerValueField(
                    .eventSourceUserData,
                    value: keySwitchSyntheticEventMarker
                )
                if let targetProcessIdentifier {
                    event.postToPid(targetProcessIdentifier)
                } else {
                    event.post(tap: .cghidEventTap)
                }
            }
            Thread.sleep(forTimeInterval: 0.004)
        }
    }
}
