import AppKit
import CoreGraphics
import KeySwitchCore

struct ClipboardSelectionCapture {
    let text: String
    fileprivate let snapshot: [[String: Data]]
}

@MainActor
struct SelectionClipboardService {
    private let pasteboard: NSPasteboard
    private let copyTimeout: TimeInterval
    private let copyPollInterval: TimeInterval
    private let restoreDelay: TimeInterval
    private let copyAction: (pid_t?) -> Void
    private let pasteAction: (pid_t?) -> Void

    init(
        pasteboard: NSPasteboard = .general,
        copyTimeout: TimeInterval = 0.4,
        copyPollInterval: TimeInterval = 0.01,
        restoreDelay: TimeInterval = 1.0,
        copyAction: ((pid_t?) -> Void)? = nil,
        pasteAction: ((pid_t?) -> Void)? = nil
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
    }

    func captureSelectedText(
        targetProcessIdentifier: pid_t?
    ) -> ClipboardSelectionCapture? {
        let snapshot = snapshotItems()
        let marker = "keyswitch-selection-\(UUID().uuidString)"
        pasteboard.clearContents()
        pasteboard.setString(marker, forType: .string)
        let markerChangeCount = pasteboard.changeCount

        copyAction(targetProcessIdentifier)

        let deadline = Date().addingTimeInterval(copyTimeout)
        while Date() < deadline {
            if pasteboard.changeCount != markerChangeCount {
                break
            }
            Thread.sleep(forTimeInterval: copyPollInterval)
        }

        guard pasteboard.changeCount != markerChangeCount,
              let selectedText = pasteboard.string(forType: .string),
              !selectedText.isEmpty,
              selectedText != marker else {
            restore(snapshot)
            return nil
        }

        return ClipboardSelectionCapture(text: selectedText, snapshot: snapshot)
    }

    func replaceSelection(
        _ capture: ClipboardSelectionCapture,
        using plan: TextOperationPlan,
        targetProcessIdentifier: pid_t?
    ) -> TextExecutionResult {
        pasteboard.clearContents()
        pasteboard.setString(plan.insertText, forType: .string)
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

    private func snapshotItems() -> [[String: Data]] {
        (pasteboard.pasteboardItems ?? []).map { item in
            item.types.reduce(into: [:]) { storedItem, type in
                if let data = item.data(forType: type) {
                    storedItem[type.rawValue] = data
                }
            }
        }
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
        pasteboard.clearContents()
        let items = snapshot.map { storedItem in
            let item = NSPasteboardItem()
            for (rawType, data) in storedItem {
                item.setData(data, forType: NSPasteboard.PasteboardType(rawType))
            }
            return item
        }
        if !items.isEmpty {
            pasteboard.writeObjects(items)
        }
    }
}
