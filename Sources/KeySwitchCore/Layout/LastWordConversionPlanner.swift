public enum LayoutPlanningError: Error, Equatable, Sendable {
    case emptyCurrentWord
    case emptyCompletedWord
}

public struct LastWordConversionPlanner: Sendable {
    private let converter: LayoutConverter

    public init(converter: LayoutConverter = LayoutConverter()) {
        self.converter = converter
    }

    public func planLastWord(from snapshot: WordBufferSnapshot) throws -> TextOperationPlan {
        guard !snapshot.currentWord.isEmpty else {
            throw LayoutPlanningError.emptyCurrentWord
        }

        let conversion = converter.toggleRuEnWithTarget(snapshot.currentWord)
        return TextOperationPlan(
            kind: .replaceLastWord,
            deleteCharacterCount: snapshot.currentWord.count,
            insertText: conversion.text,
            undoRecord: UndoRecord(
                operationKind: .replaceLastWord,
                deletedCharacterCount: conversion.text.count,
                insertedCharacterCount: snapshot.currentWord.count,
                restoreText: snapshot.currentWord
            ),
            safeSummary: "Replace current word: delete \(snapshot.currentWord.count), insert \(conversion.text.count).",
            targetLayout: conversion.targetLayout
        )
    }

    public func planCompletedWord(from snapshot: WordBufferSnapshot) throws -> TextOperationPlan {
        guard let completedWord = snapshot.completedWord, !completedWord.isEmpty else {
            throw LayoutPlanningError.emptyCompletedWord
        }

        let delimiter = snapshot.completedDelimiter ?? ""
        let conversion = converter.toggleRuEnWithTarget(completedWord)
        let converted = conversion.text + delimiter
        let original = completedWord + delimiter

        return TextOperationPlan(
            kind: .replaceCompletedWord,
            deleteCharacterCount: original.count,
            insertText: converted,
            undoRecord: UndoRecord(
                operationKind: .replaceCompletedWord,
                deletedCharacterCount: converted.count,
                insertedCharacterCount: original.count,
                restoreText: original
            ),
            safeSummary: "Replace completed word: delete \(original.count), insert \(converted.count).",
            targetLayout: conversion.targetLayout
        )
    }

    public func planText(
        _ text: String,
        kind: TextOperationKind
    ) throws -> TextOperationPlan {
        guard !text.isEmpty else {
            throw LayoutPlanningError.emptyCurrentWord
        }

        let conversion = kind == .replaceSelection
            ? converter.toggleSelection(text)
            : converter.toggleRuEnWithTarget(text)
        return TextOperationPlan(
            kind: kind,
            deleteCharacterCount: text.count,
            insertText: conversion.text,
            undoRecord: UndoRecord(
                operationKind: kind,
                deletedCharacterCount: conversion.text.count,
                insertedCharacterCount: text.count,
                restoreText: text
            ),
            safeSummary: "Replace \(kind.rawValue): delete \(text.count), insert \(conversion.text.count).",
            targetLayout: conversion.targetLayout
        )
    }
}
