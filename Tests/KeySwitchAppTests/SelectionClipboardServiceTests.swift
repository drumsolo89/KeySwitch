import KeySwitchCore
import Testing
@testable import KeySwitchApp

@Suite(.serialized)
struct SelectionClipboardServiceTests {
    @Test @MainActor
    func capturesConvertsAndPastesSelectedText() async throws {
        let pasteboard = InMemoryPasteboardStore()
        pasteboard.writeString("original clipboard")
        var pastedText: String?

        let service = SelectionClipboardService(
            pasteboard: pasteboard,
            copyTimeout: 0.05,
            restoreDelay: 0.05,
            copyAction: { _ in
                pasteboard.writeString("ghdtn 'nj yfdfkmysq")
            },
            pasteAction: { _ in
                pastedText = pasteboard.readString()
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
        #expect(pasteboard.readString() == "original clipboard")
    }

    @Test @MainActor
    func capturesAndConvertsMixedLanguageSelectionWordByWord() throws {
        let pasteboard = InMemoryPasteboardStore()
        var pastedText: String?
        let service = SelectionClipboardService(
            pasteboard: pasteboard,
            copyTimeout: 0.05,
            copyAction: { _ in
                pasteboard.writeString("ghbdtn цщкдв!")
            },
            pasteAction: { _ in
                pastedText = pasteboard.readString()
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
        #expect(pastedText == "привет world!")
        #expect(plan.targetLayout == nil)
    }

    @Test @MainActor
    func restoresClipboardWhenThereIsNoSelection() {
        let pasteboard = InMemoryPasteboardStore()
        pasteboard.writeString("keep me")
        let service = SelectionClipboardService(
            pasteboard: pasteboard,
            copyTimeout: 0.01,
            copyPollInterval: 0.002,
            copyAction: { _ in }
        )

        let capture = service.captureSelectedText(targetProcessIdentifier: nil)

        #expect(capture == nil)
        #expect(pasteboard.readString() == "keep me")
    }

    @Test @MainActor
    func preservesClipboardChangedAfterSelectionPaste() async throws {
        let pasteboard = InMemoryPasteboardStore()
        pasteboard.writeString("original")
        let service = SelectionClipboardService(
            pasteboard: pasteboard,
            copyTimeout: 0.05,
            restoreDelay: 0.05,
            copyAction: { _ in
                pasteboard.writeString("hello")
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
        pasteboard.writeString("new user value")
        try await Task.sleep(nanoseconds: 100_000_000)

        #expect(pasteboard.readString() == "new user value")
    }

    @Test @MainActor
    func replacesPreviousTextOnlyAfterExactPreflightMatch() async throws {
        let pasteboard = InMemoryPasteboardStore()
        pasteboard.writeString("original clipboard")
        var selectedCharacterCount = 0
        var pastedText: String?

        let service = SelectionClipboardService(
            pasteboard: pasteboard,
            copyTimeout: 0.05,
            restoreDelay: 0.05,
            copyAction: { _ in
                pasteboard.writeString("ыва")
            },
            pasteAction: { _ in
                pastedText = pasteboard.readString()
            },
            selectPreviousCharacterAction: { _ in
                selectedCharacterCount += 1
            }
        )
        let plan = try LastWordConversionPlanner().planLastWord(
            from: WordBufferSnapshot(currentWord: "ыва")
        )

        let result = service.replacePreviousText(
            using: plan,
            targetProcessIdentifier: nil
        )

        #expect(result.executed)
        #expect(selectedCharacterCount == 3)
        #expect(pastedText == "sdf")
        try await Task.sleep(nanoseconds: 100_000_000)
        #expect(pasteboard.readString() == "original clipboard")
    }

    @Test @MainActor
    func cancelsReplacementWhenPreflightWouldDeletePreviousText() throws {
        let pasteboard = InMemoryPasteboardStore()
        pasteboard.writeString("original clipboard")
        var didPaste = false
        var didCollapseSelection = false

        let service = SelectionClipboardService(
            pasteboard: pasteboard,
            copyTimeout: 0.05,
            copyAction: { _ in
                pasteboard.writeString("часть предыдущего текста")
            },
            pasteAction: { _ in didPaste = true },
            selectPreviousCharacterAction: { _ in },
            collapseSelectionAction: { _ in didCollapseSelection = true }
        )
        let plan = try LastWordConversionPlanner().planLastWord(
            from: WordBufferSnapshot(currentWord: "ыва")
        )

        let result = service.replacePreviousText(
            using: plan,
            targetProcessIdentifier: nil
        )

        #expect(!result.executed)
        #expect(!didPaste)
        #expect(didCollapseSelection)
        #expect(pasteboard.readString() == "original clipboard")
    }
}
