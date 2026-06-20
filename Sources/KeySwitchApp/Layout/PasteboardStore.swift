import AppKit
import Foundation

@MainActor
protocol PasteboardStore: AnyObject {
    var changeCount: Int { get }
    func readString() -> String?
    func writeString(_ string: String)
    func snapshotItems() -> [[String: Data]]
    func replaceItems(_ items: [[String: Data]])
}

@MainActor
final class SystemPasteboardStore: PasteboardStore {
    private let pasteboard: NSPasteboard

    init(pasteboard: NSPasteboard = .general) {
        self.pasteboard = pasteboard
    }

    var changeCount: Int {
        pasteboard.changeCount
    }

    func readString() -> String? {
        pasteboard.string(forType: .string)
    }

    func writeString(_ string: String) {
        pasteboard.clearContents()
        pasteboard.setString(string, forType: .string)
    }

    func snapshotItems() -> [[String: Data]] {
        (pasteboard.pasteboardItems ?? []).map { item in
            item.types.reduce(into: [:]) { storedItem, type in
                if let data = item.data(forType: type) {
                    storedItem[type.rawValue] = data
                }
            }
        }
    }

    func replaceItems(_ items: [[String: Data]]) {
        pasteboard.clearContents()
        let pasteboardItems = items.map { storedItem in
            let item = NSPasteboardItem()
            for (rawType, data) in storedItem {
                item.setData(data, forType: NSPasteboard.PasteboardType(rawType))
            }
            return item
        }
        if !pasteboardItems.isEmpty {
            pasteboard.writeObjects(pasteboardItems)
        }
    }
}
