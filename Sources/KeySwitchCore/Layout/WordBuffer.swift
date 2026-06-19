public struct WordBufferSnapshot: Equatable, Sendable {
    public var currentWord: String
    public var completedWord: String?
    public var completedDelimiter: String?

    public init(currentWord: String = "", completedWord: String? = nil, completedDelimiter: String? = nil) {
        self.currentWord = currentWord
        self.completedWord = completedWord
        self.completedDelimiter = completedDelimiter
    }
}

public struct WordBuffer: Sendable {
    private var currentWord = ""
    private var completedWord: String?
    private var completedDelimiter: String?

    public init() {}

    public mutating func ingest(_ character: Character) {
        if Self.isDelimiter(character) {
            if !currentWord.isEmpty {
                completedWord = currentWord
                completedDelimiter = String(character)
            }
            currentWord = ""
        } else {
            currentWord.append(character)
        }
    }

    public mutating func reset() {
        currentWord = ""
        completedWord = nil
        completedDelimiter = nil
    }

    public mutating func replaceCurrentWord(with word: String) {
        currentWord = word
        completedWord = nil
        completedDelimiter = nil
    }

    public mutating func replaceCompletedWord(with word: String) {
        currentWord = ""
        if let last = word.last, Self.isDelimiter(last) {
            completedWord = String(word.dropLast())
            completedDelimiter = String(last)
        } else {
            completedWord = word
            completedDelimiter = nil
        }
    }

    public mutating func deleteBackward() {
        if !currentWord.isEmpty {
            currentWord.removeLast()
        } else {
            completedWord = nil
            completedDelimiter = nil
        }
    }

    public func snapshot() -> WordBufferSnapshot {
        WordBufferSnapshot(
            currentWord: currentWord,
            completedWord: completedWord,
            completedDelimiter: completedDelimiter
        )
    }

    public static func isDelimiter(_ character: Character) -> Bool {
        if character.isWhitespace {
            return true
        }
        if potentialLayoutLetterKeys.contains(character) {
            return false
        }
        return ["!", "\n", "\t"].contains(character)
    }

    public static let potentialLayoutLetterKeys: Set<Character> = [
        "[", "]", ";", ":", "'", "\"", ",", "<", ".", ">", "/", "?"
    ]
}
