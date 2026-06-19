import AppKit

@MainActor
final class ClipboardGuard {
    private let pasteboard: NSPasteboard

    init(pasteboard: NSPasteboard = .general) {
        self.pasteboard = pasteboard
    }

    func pasteTemporaryString(_ text: String, restoreAfter delay: TimeInterval = 0.25) {
        let targetPasteboard = pasteboard
        let snapshot = snapshotItems(from: targetPasteboard)

        targetPasteboard.clearContents()
        targetPasteboard.setString(text, forType: .string)
        let temporaryChangeCount = targetPasteboard.changeCount

        DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
            guard targetPasteboard.changeCount == temporaryChangeCount else {
                return
            }

            targetPasteboard.clearContents()
            let restoredItems = snapshot.map { storedItem in
                let item = NSPasteboardItem()
                for (type, data) in storedItem {
                    item.setData(data, forType: type)
                }
                return item
            }
            if !restoredItems.isEmpty {
                targetPasteboard.writeObjects(restoredItems)
            }
        }
    }

    private func snapshotItems(
        from pasteboard: NSPasteboard
    ) -> [[NSPasteboard.PasteboardType: Data]] {
        (pasteboard.pasteboardItems ?? []).map { item in
            item.types.reduce(into: [:]) { storedItem, type in
                if let data = item.data(forType: type) {
                    storedItem[type] = data
                }
            }
        }
    }
}
