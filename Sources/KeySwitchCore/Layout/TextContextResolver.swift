import Foundation

public struct TextRange: Equatable, Sendable {
    public var location: Int
    public var length: Int

    public init(location: Int, length: Int) {
        self.location = location
        self.length = length
    }
}

public struct ResolvedTextTarget: Equatable, Sendable {
    public var kind: TextOperationKind
    public var range: TextRange
    public var text: String

    public init(kind: TextOperationKind, range: TextRange, text: String) {
        self.kind = kind
        self.range = range
        self.text = text
    }
}

public struct TextContextResolver: Sendable {
    public init() {}

    public func resolve(text: String, selection: TextRange) -> ResolvedTextTarget? {
        let value = text as NSString
        guard selection.location >= 0,
              selection.length >= 0,
              NSMaxRange(NSRange(location: selection.location, length: selection.length)) <= value.length else {
            return nil
        }

        if selection.length > 0 {
            return ResolvedTextTarget(
                kind: .replaceSelection,
                range: selection,
                text: value.substring(with: NSRange(location: selection.location, length: selection.length))
            )
        }

        guard selection.location > 0 else {
            return nil
        }

        var start = selection.location
        var sawTrailingDelimiter = false

        while start > 0, isDelimiter(in: value, at: start - 1) {
            start -= 1
            sawTrailingDelimiter = true
        }

        let wordEnd = start
        while start > 0, !isDelimiter(in: value, at: start - 1) {
            start -= 1
        }

        guard wordEnd > start else {
            return nil
        }

        let range = TextRange(location: start, length: selection.location - start)
        return ResolvedTextTarget(
            kind: sawTrailingDelimiter ? .replaceCompletedWord : .replaceLastWord,
            range: range,
            text: value.substring(with: NSRange(location: range.location, length: range.length))
        )
    }

    private func isDelimiter(in value: NSString, at index: Int) -> Bool {
        let codeUnit = value.character(at: index)
        guard let scalar = UnicodeScalar(codeUnit) else {
            return false
        }
        let character = Character(String(scalar))
        if WordBuffer.potentialLayoutLetterKeys.contains(character) {
            let hasPrevious = index > 0
            let hasNext = index + 1 < value.length
            guard hasPrevious, hasNext,
                  let previousScalar = UnicodeScalar(value.character(at: index - 1)),
                  let nextScalar = UnicodeScalar(value.character(at: index + 1)) else {
                return true
            }
            let previous = Character(String(previousScalar))
            let next = Character(String(nextScalar))
            return previous.isWhitespace || next.isWhitespace
        }
        return WordBuffer.isDelimiter(character)
    }
}
