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
    private let snippetInsertionPlanner = SnippetInsertionPlanner()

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
                guard let target,
                      accessibilityTextService.select(target) else {
                    return TextExecutionResult(
                        executed: false,
                        summary: "Blocked replacement: source text could not be selected safely.",
                        undoRecord: nil
                    )
                }
                simulateKeyboard(
                    plan,
                    targetProcessIdentifier: targetProcessIdentifier
                )
                strategy = "selected-paste"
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
            return TextExecutionResult(
                executed: false,
                summary: "Undo blocked: source text could not be verified.",
                undoRecord: undoRecord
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
            let strategy = snippetInsertionPlanner.strategy(for: insertionMode)
            switch strategy {
            case .layoutIndependentPaste:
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
                summary: "Inserted snippet with \(text.count) chars using \(strategy.rawValue).",
                undoRecord: nil
            )
        }
    }

    private func simulateKeyboard(
        _ plan: TextOperationPlan,
        targetProcessIdentifier: pid_t?
    ) {
        clipboardGuard.pasteTemporaryString(plan.insertText, restoreAfter: 1.0)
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

}
