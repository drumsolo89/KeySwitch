import Foundation

@MainActor
final class ClipboardGuard {
    private let pasteboard: PasteboardStore

    init(pasteboard: PasteboardStore = SystemPasteboardStore()) {
        self.pasteboard = pasteboard
    }

    func pasteTemporaryString(_ text: String, restoreAfter delay: TimeInterval = 0.25) {
        let snapshot = pasteboard.snapshotItems()

        pasteboard.writeString(text)
        let temporaryChangeCount = pasteboard.changeCount

        Task { @MainActor in
            try? await Task.sleep(
                nanoseconds: UInt64(delay * 1_000_000_000)
            )
            guard pasteboard.changeCount == temporaryChangeCount else {
                return
            }
            pasteboard.replaceItems(snapshot)
        }
    }
}
