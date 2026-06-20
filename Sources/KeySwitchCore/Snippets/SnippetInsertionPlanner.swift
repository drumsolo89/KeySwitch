public enum SnippetInsertionStrategy: String, Equatable, Sendable {
    case layoutIndependentPaste
}

public struct SnippetInsertionPlanner: Sendable {
    public init() {}

    public func strategy(for mode: SnippetInsertionMode) -> SnippetInsertionStrategy {
        switch mode {
        case .paste, .type, .clipboardFallback:
            .layoutIndependentPaste
        }
    }
}
