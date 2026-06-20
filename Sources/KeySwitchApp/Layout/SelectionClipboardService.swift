import AppKit
import CoreGraphics
import KeySwitchCore

struct ClipboardSelectionCapture {
    let text: String
    fileprivate let snapshot: [[String: Data]]
}

@MainActor
struct SelectionClipboardService {
    private let pasteboard: PasteboardStore
    private let copyTimeout: TimeInterval
    private let copyPollInterval: TimeInterval
    private let restoreDelay: TimeInterval
    private let copyAction: (pid_t?) -> Void
    private let pasteAction: (pid_t?) -> Void
    private let selectPreviousCharacterAction: (pid_t?) -> Void
    private let collapseSelectionAction: (pid_t?) -> Void

    init(
        pasteboard: PasteboardStore = SystemPasteboardStore(),
        copyTimeout: TimeInterval = 0.4,
        copyPollInterval: TimeInterval = 0.01,
        restoreDelay: TimeInterval = 1.0,
        copyAction: ((pid_t?) -> Void)? = nil,
        pasteAction: ((pid_t?) -> Void)? = nil,
        selectPreviousCharacterAction: ((pid_t?) -> Void)? = nil,
        collapseSelectionAction: ((pid_t?) -> Void)? = nil
    ) {
        self.pasteboard = pasteboard
        self.copyTimeout = copyTimeout
        self.copyPollInterval = copyPollInterval
        self.restoreDelay = restoreDelay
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

    func replacePreviousText(
        using plan: TextOperationPlan,
        targetProcessIdentifier: pid_t?
    ) -> TextExecutionResult {
        let snapshot = snapshotItems()
        let marker = "keyswitch-preflight-\(UUID().uuidString)"
        pasteboard.writeString(marker)
        let markerChangeCount = pasteboard.changeCount

        for _ in 0..<plan.deleteCharacterCount {
            selectPreviousCharacterAction(targetProcessIdentifier)
            Thread.sleep(forTimeInterval: 0.008)
        }
        copyAction(targetProcessIdentifier)
        waitForPasteboardChange(from: markerChangeCount)

        guard pasteboard.changeCount != markerChangeCount,
              pasteboard.readString() == plan.undoRecord.restoreText else {
            collapseSelectionAction(targetProcessIdentifier)
            restore(snapshot)
            return TextExecutionResult(
                executed: false,
                summary: "Blocked [verified-keyboard-selection]: source text mismatch.",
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
