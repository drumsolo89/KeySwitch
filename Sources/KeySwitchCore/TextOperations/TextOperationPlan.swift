public enum TextOperationKind: String, Codable, Sendable {
    case replaceLastWord
    case replaceCompletedWord
    case replaceSelection
}

public struct UndoRecord: Codable, Equatable, Sendable {
    public var operationKind: TextOperationKind
    public var deletedCharacterCount: Int
    public var insertedCharacterCount: Int
    public var restoreText: String

    public init(
        operationKind: TextOperationKind,
        deletedCharacterCount: Int,
        insertedCharacterCount: Int,
        restoreText: String
    ) {
        self.operationKind = operationKind
        self.deletedCharacterCount = deletedCharacterCount
        self.insertedCharacterCount = insertedCharacterCount
        self.restoreText = restoreText
    }
}

public struct TextOperationPlan: Codable, Equatable, Sendable {
    public var kind: TextOperationKind
    public var deleteCharacterCount: Int
    public var insertText: String
    public var undoRecord: UndoRecord
    public var safeSummary: String
    public var targetLayout: KeyboardLayout?

    public init(
        kind: TextOperationKind,
        deleteCharacterCount: Int,
        insertText: String,
        undoRecord: UndoRecord,
        safeSummary: String,
        targetLayout: KeyboardLayout? = nil
    ) {
        self.kind = kind
        self.deleteCharacterCount = deleteCharacterCount
        self.insertText = insertText
        self.undoRecord = undoRecord
        self.safeSummary = safeSummary
        self.targetLayout = targetLayout
    }
}
