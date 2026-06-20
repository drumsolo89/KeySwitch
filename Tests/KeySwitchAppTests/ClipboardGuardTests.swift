import Testing
@testable import KeySwitchApp

@Test @MainActor
func restoresClipboardSnapshotAfterTemporaryPaste() async throws {
    let pasteboard = makePasteboard()
    pasteboard.writeString("original")
    let guardInstance = ClipboardGuard(pasteboard: pasteboard)

    guardInstance.pasteTemporaryString("temporary", restoreAfter: 0.02)
    #expect(pasteboard.readString() == "temporary")

    try await Task.sleep(for: .milliseconds(100))
    #expect(pasteboard.readString() == "original")
}

@Test @MainActor
func preservesClipboardChangedDuringRestoreDelay() async throws {
    let pasteboard = makePasteboard()
    pasteboard.writeString("original")
    let guardInstance = ClipboardGuard(pasteboard: pasteboard)

    guardInstance.pasteTemporaryString("temporary", restoreAfter: 0.05)
    pasteboard.writeString("user update")

    try await Task.sleep(for: .milliseconds(120))
    #expect(pasteboard.readString() == "user update")
}

@Test @MainActor
func preservesMixedCaseSnippetTextExactly() {
    let pasteboard = makePasteboard()
    let guardInstance = ClipboardGuard(pasteboard: pasteboard)

    guardInstance.pasteTemporaryString("DemoCase070589", restoreAfter: 1.0)

    #expect(pasteboard.readString() == "DemoCase070589")
}

@MainActor
private func makePasteboard() -> InMemoryPasteboardStore {
    InMemoryPasteboardStore()
}
