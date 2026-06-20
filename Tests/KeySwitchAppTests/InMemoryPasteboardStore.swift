import Foundation
@testable import KeySwitchApp

@MainActor
final class InMemoryPasteboardStore: PasteboardStore {
    private static let stringType = "public.utf8-plain-text"
    private(set) var changeCount = 0
    private var items: [[String: Data]] = []

    func readString() -> String? {
        guard let data = items.first?[Self.stringType] else {
            return nil
        }
        return String(data: data, encoding: .utf8)
    }

    func writeString(_ string: String) {
        items = [[Self.stringType: Data(string.utf8)]]
        changeCount += 1
    }

    func snapshotItems() -> [[String: Data]] {
        items
    }

    func replaceItems(_ items: [[String: Data]]) {
        self.items = items
        changeCount += 1
    }
}
