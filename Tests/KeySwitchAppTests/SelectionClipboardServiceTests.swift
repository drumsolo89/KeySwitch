import AppKit
import KeySwitchCore
import Testing
@testable import KeySwitchApp

@Suite(.serialized)
struct SelectionClipboardServiceTests {
    @Test @MainActor
    func capturesConvertsAndPastesSelectedText() async throws {
        let pasteboard = NSPasteboard(name: .init("keyswitch-selection-capture-test"))
        pasteboard.clearContents()
        pasteboard.setString("original clipboard", forType: .string)
        var pastedText: String?

        let service = SelectionClipboardService(
            pasteboard: pasteboard,
            copyTimeout: 0.05,
            restoreDelay: 0.05,
            copyAction: { _ in
                pasteboard.clearContents()
                pasteboard.setString("ghdtn 'nj yfdfkmysq", forType: .string)
            },
            pasteAction: { _ in
                pastedText = pasteboard.string(forType: .string)
            }
        )

        let capture = try #require(
            service.captureSelectedText(targetProcessIdentifier: nil)
        )
        let plan = try LastWordConversionPlanner().planText(
            capture.text,
            kind: .replaceSelection
        )
        let result = service.replaceSelection(
            capture,
            using: plan,
            targetProcessIdentifier: nil
        )

        #expect(result.executed)
        #expect(pastedText == "првет это навальный")
        try await Task.sleep(nanoseconds: 100_000_000)
        #expect(pasteboard.string(forType: .string) == "original clipboard")
        pasteboard.releaseGlobally()
    }

    @Test @MainActor
    func restoresClipboardWhenThereIsNoSelection() {
        let pasteboard = NSPasteboard(name: .init("keyswitch-selection-empty-test"))
        pasteboard.clearContents()
        pasteboard.setString("keep me", forType: .string)
        let service = SelectionClipboardService(
            pasteboard: pasteboard,
            copyTimeout: 0.01,
            copyPollInterval: 0.002,
            copyAction: { _ in }
        )

        let capture = service.captureSelectedText(targetProcessIdentifier: nil)

        #expect(capture == nil)
        #expect(pasteboard.string(forType: .string) == "keep me")
        pasteboard.releaseGlobally()
    }

    @Test @MainActor
    func preservesClipboardChangedAfterSelectionPaste() async throws {
        let pasteboard = NSPasteboard(name: .init("keyswitch-selection-newer-clipboard-test"))
        pasteboard.clearContents()
        pasteboard.setString("original", forType: .string)
        let service = SelectionClipboardService(
            pasteboard: pasteboard,
            copyTimeout: 0.05,
            restoreDelay: 0.05,
            copyAction: { _ in
                pasteboard.clearContents()
                pasteboard.setString("hello", forType: .string)
            },
            pasteAction: { _ in }
        )
        let capture = try #require(
            service.captureSelectedText(targetProcessIdentifier: nil)
        )
        let plan = try LastWordConversionPlanner().planText(
            capture.text,
            kind: .replaceSelection
        )

        _ = service.replaceSelection(
            capture,
            using: plan,
            targetProcessIdentifier: nil
        )
        pasteboard.clearContents()
        pasteboard.setString("new user value", forType: .string)
        try await Task.sleep(nanoseconds: 100_000_000)

        #expect(pasteboard.string(forType: .string) == "new user value")
        pasteboard.releaseGlobally()
    }
}
