import AppKit
import CoreGraphics
import KeySwitchCore

struct ClipboardSelectionCapture {
    let text: String
    fileprivate let snapshot: [[String: Data]]
}

@MainActor
struct SelectionClipboardService {
    private nonisolated static let defaultSelectionStepDelay: TimeInterval = 0.008
    private nonisolated static let defaultSelectionSettleDelay: TimeInterval = 0.0
    private nonisolated static let wordSelectionStepDelay: TimeInterval = 0.03
    private nonisolated static let wordSelectionSettleDelay: TimeInterval = 0.1

    private let pasteboard: PasteboardStore
    private let copyTimeout: TimeInterval
    private let copyPollInterval: TimeInterval
    private let restoreDelay: TimeInterval
    private let selectionStepDelay: TimeInterval
    private let selectionSettleDelay: TimeInterval
    private let copyAction: (pid_t?) -> Void
    private let pasteAction: (pid_t?) -> Void
    private let selectPreviousCharacterAction: (pid_t?) -> Void
    private let selectCurrentWordAction: (pid_t?) -> Void
    private let collapseSelectionAction: (pid_t?) -> Void

    init(
        pasteboard: PasteboardStore = SystemPasteboardStore(),
        copyTimeout: TimeInterval = 0.4,
        copyPollInterval: TimeInterval = 0.01,
        restoreDelay: TimeInterval = 1.0,
        selectionStepDelay: TimeInterval = Self.defaultSelectionStepDelay,
        selectionSettleDelay: TimeInterval = Self.defaultSelectionSettleDelay,
        copyAction: ((pid_t?) -> Void)? = nil,
        pasteAction: ((pid_t?) -> Void)? = nil,
        selectPreviousCharacterAction: ((pid_t?) -> Void)? = nil,
        selectCurrentWordAction: ((pid_t?) -> Void)? = nil,
        collapseSelectionAction: ((pid_t?) -> Void)? = nil
    ) {
        self.pasteboard = pasteboard
        self.copyTimeout = copyTimeout
        self.copyPollInterval = copyPollInterval
        self.restoreDelay = restoreDelay
        self.selectionStepDelay = selectionStepDelay
        self.selectionSettleDelay = selectionSettleDelay
        self.copyAction = copyAction ?? { processIdentifier in
            Self.postKey(
                virtualKey: 0x08,
                flags: .maskCommand,
                targetProcessIdentifier: processIdentifier
            )
        }
        self.pasteAction = pasteAction ?? { processIdentifier in
            Self.postKey(
                virtualKey: 0x09,
                flags: .maskCommand,
                targetProcessIdentifier: processIdentifier
            )
        }
        self.selectPreviousCharacterAction = selectPreviousCharacterAction ?? { processIdentifier in
            Self.postKey(
                virtualKey: 0x7B,
                flags: .maskShift,
                targetProcessIdentifier: processIdentifier
            )
        }
        self.selectCurrentWordAction = selectCurrentWordAction ?? { processIdentifier in
            Self.postKey(
                virtualKey: 0x7B,
                flags: .maskAlternate,
                targetProcessIdentifier: processIdentifier
            )
            Thread.sleep(forTimeInterval: 0.03)
            Self.postKey(
                virtualKey: 0x7C,
                flags: [.maskShift, .maskAlternate],
                targetProcessIdentifier: processIdentifier
            )
        }
        self.collapseSelectionAction = collapseSelectionAction ?? { processIdentifier in
            Self.postKey(
                virtualKey: 0x7C,
                flags: [],
                targetProcessIdentifier: processIdentifier
            )
        }
    }

    func captureSelectedText(
        targetProcessIdentifier: pid_t?
    ) -> ClipboardSelectionCapture? {
        let snapshot = snapshotItems()
        let marker = "keyswitch-selection-\(UUID().uuidString)"
        pasteboard.writeString(marker)
        let markerChangeCount = pasteboard.changeCount

        copyAction(targetProcessIdentifier)

        waitForPasteboardChange(from: markerChangeCount)

        guard pasteboard.changeCount != markerChangeCount,
              let selectedText = pasteboard.readString(),
              !selectedText.isEmpty,
              selectedText != marker else {
            restore(snapshot)
            return nil
        }

        return ClipboardSelectionCapture(text: selectedText, snapshot: snapshot)
    }

    func capturePreviousWord(
        targetProcessIdentifier: pid_t?
    ) -> ClipboardSelectionCapture? {
        let snapshot = snapshotItems()
        let bundleIdentifier = Self.bundleIdentifier(for: targetProcessIdentifier)
        let timings = Self.selectionTimings(
            for: bundleIdentifier,
            stepDelay: selectionStepDelay,
            settleDelay: selectionSettleDelay
        )
        let marker = "keyswitch-current-word-\(UUID().uuidString)"
        pasteboard.writeString(marker)
        let markerChangeCount = pasteboard.changeCount

        selectCurrentWordAction(targetProcessIdentifier)
        Thread.sleep(forTimeInterval: max(timings.settleDelay, 0.1))
        copyAction(targetProcessIdentifier)
        waitForPasteboardChange(from: markerChangeCount)

        guard pasteboard.changeCount != markerChangeCount,
              let selectedText = pasteboard.readString(),
              !selectedText.isEmpty,
              selectedText != marker else {
            collapseSelectionAction(targetProcessIdentifier)
            restore(snapshot)
            return nil
        }

        return ClipboardSelectionCapture(text: selectedText, snapshot: snapshot)
    }

    func replacePreviousText(
        using plan: TextOperationPlan,
        targetProcessIdentifier: pid_t?
    ) -> TextExecutionResult {
        let snapshot = snapshotItems()
        let bundleIdentifier = Self.bundleIdentifier(for: targetProcessIdentifier)
        let timings = Self.selectionTimings(
            for: bundleIdentifier,
            stepDelay: selectionStepDelay,
            settleDelay: selectionSettleDelay
        )

        var preflightMatched = false
        var capturedText: String?
        for attempt in 0..<2 {
            if attempt > 0 {
                collapseSelectionAction(targetProcessIdentifier)
                Thread.sleep(forTimeInterval: timings.settleDelay)
            }

            let marker = "keyswitch-preflight-\(UUID().uuidString)"
            pasteboard.writeString(marker)
            let markerChangeCount = pasteboard.changeCount
            for _ in 0..<plan.deleteCharacterCount {
                selectPreviousCharacterAction(targetProcessIdentifier)
                Thread.sleep(forTimeInterval: timings.stepDelay)
            }
            Thread.sleep(forTimeInterval: timings.settleDelay)
            copyAction(targetProcessIdentifier)
            waitForPasteboardChange(from: markerChangeCount)
            capturedText = pasteboard.readString()

            if pasteboard.changeCount != markerChangeCount,
               capturedText == plan.undoRecord.restoreText {
                preflightMatched = true
                break
            }
        }

        guard preflightMatched else {
            collapseSelectionAction(targetProcessIdentifier)
            restore(snapshot)
            return TextExecutionResult(
                executed: false,
                summary: "Blocked [verified-keyboard-selection]: source text mismatch (expected \(plan.undoRecord.restoreText.debugDescription), captured \(capturedText.debugDescription)).",
                undoRecord: nil
            )
        }

        pasteboard.writeString(plan.insertText)
        let replacementChangeCount = pasteboard.changeCount
        Thread.sleep(forTimeInterval: 0.04)
        pasteAction(targetProcessIdentifier)
        restore(
            snapshot,
            after: restoreDelay,
            ifCurrentChangeCountIs: replacementChangeCount
        )

        return TextExecutionResult(
            executed: true,
            summary: "Executed [verified-keyboard-selection]: \(plan.safeSummary)",
            undoRecord: plan.undoRecord
        )
    }

    nonisolated static func selectionTimings(
        for bundleIdentifier: String?,
        stepDelay: TimeInterval,
        settleDelay: TimeInterval
    ) -> (stepDelay: TimeInterval, settleDelay: TimeInterval) {
        guard bundleIdentifier == "com.microsoft.Word" else {
            return (stepDelay, settleDelay)
        }
        return (
            max(stepDelay, wordSelectionStepDelay),
            max(settleDelay, wordSelectionSettleDelay)
        )
    }

    private static func bundleIdentifier(for processIdentifier: pid_t?) -> String? {
        if let processIdentifier,
           let bundleIdentifier = NSRunningApplication(
               processIdentifier: processIdentifier
           )?.bundleIdentifier {
            return bundleIdentifier
        }
        return NSWorkspace.shared.frontmostApplication?.bundleIdentifier
    }

    func replaceSelection(
        _ capture: ClipboardSelectionCapture,
        using plan: TextOperationPlan,
        targetProcessIdentifier: pid_t?
    ) -> TextExecutionResult {
        pasteboard.writeString(plan.insertText)
        let replacementChangeCount = pasteboard.changeCount

        Thread.sleep(forTimeInterval: 0.04)
        pasteAction(targetProcessIdentifier)
        restore(
            capture.snapshot,
            after: restoreDelay,
            ifCurrentChangeCountIs: replacementChangeCount
        )

        return TextExecutionResult(
            executed: true,
            summary: "Executed [clipboard-selection]: \(plan.safeSummary)",
            undoRecord: plan.undoRecord
        )
    }

    private static func postKey(
        virtualKey: CGKeyCode,
        flags: CGEventFlags,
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

    private func waitForPasteboardChange(from changeCount: Int) {
        let deadline = Date().addingTimeInterval(copyTimeout)
        while Date() < deadline {
            if pasteboard.changeCount != changeCount {
                return
            }
            Thread.sleep(forTimeInterval: copyPollInterval)
        }
    }

    private func snapshotItems() -> [[String: Data]] {
        pasteboard.snapshotItems()
    }

    private func restore(
        _ snapshot: [[String: Data]],
        after delay: TimeInterval? = nil,
        ifCurrentChangeCountIs expectedChangeCount: Int? = nil
    ) {
        if let delay {
            Task { @MainActor in
                try? await Task.sleep(
                    nanoseconds: UInt64(delay * 1_000_000_000)
                )
                restoreNow(
                    snapshot,
                    ifCurrentChangeCountIs: expectedChangeCount
                )
            }
        } else {
            restoreNow(
                snapshot,
                ifCurrentChangeCountIs: expectedChangeCount
            )
        }
    }

    private func restoreNow(
        _ snapshot: [[String: Data]],
        ifCurrentChangeCountIs expectedChangeCount: Int?
    ) {
        if let expectedChangeCount,
           pasteboard.changeCount != expectedChangeCount {
            return
        }
        pasteboard.replaceItems(snapshot)
    }
}
