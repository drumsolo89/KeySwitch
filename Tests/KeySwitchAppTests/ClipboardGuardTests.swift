import AppKit
import Testing
@testable import KeySwitchApp

@Test @MainActor
func restoresClipboardSnapshotAfterTemporaryPaste() async throws {
    let pasteboard = makePasteboard()
    pasteboard.setString("original", forType: .string)
    let guardInstance = ClipboardGuard(pasteboard: pasteboard)

    guardInstance.pasteTemporaryString("temporary", restoreAfter: 0.02)
    #expect(pasteboard.string(forType: .string) == "temporary")

    try await Task.sleep(for: .milliseconds(100))
    #expect(pasteboard.string(forType: .string) == "original")
}

@Test @MainActor
func preservesClipboardChangedDuringRestoreDelay() async throws {
    let pasteboard = makePasteboard()
    pasteboard.setString("original", forType: .string)
    let guardInstance = ClipboardGuard(pasteboard: pasteboard)

    guardInstance.pasteTemporaryString("temporary", restoreAfter: 0.05)
    pasteboard.clearContents()
    pasteboard.setString("user update", forType: .string)

    try await Task.sleep(for: .milliseconds(120))
    #expect(pasteboard.string(forType: .string) == "user update")
}

@Test @MainActor
func preservesMixedCaseSnippetTextExactly() {
    let pasteboard = makePasteboard()
    let guardInstance = ClipboardGuard(pasteboard: pasteboard)

    guardInstance.pasteTemporaryString("DrumSolo070589", restoreAfter: 1.0)

    #expect(pasteboard.string(forType: .string) == "DrumSolo070589")
}

@MainActor
private func makePasteboard() -> NSPasteboard {
    NSPasteboard(name: NSPasteboard.Name("pro.jarvise.keyswitch.tests.\(UUID().uuidString)"))
}
