public enum SnippetInsertionMode: String, Codable, Sendable, CaseIterable, Identifiable {
    case paste
    case type
    case clipboardFallback

    public var id: Self { self }
}

public struct Snippet: Codable, Equatable, Sendable, Identifiable {
    public var id: String
    public var title: String
    public var groupId: String?
    public var body: String
    public var enabled: Bool
    public var sensitive: Bool
    public var insertionMode: SnippetInsertionMode
    public var hotkey: HotkeyDescriptor?

    public init(
        id: String,
        title: String,
        groupId: String? = nil,
        body: String,
        enabled: Bool = true,
        sensitive: Bool = false,
        insertionMode: SnippetInsertionMode = .paste,
        hotkey: HotkeyDescriptor? = nil
    ) {
        self.id = id
        self.title = title
        self.groupId = groupId
        self.body = body
        self.enabled = enabled
        self.sensitive = sensitive
        self.insertionMode = insertionMode
        self.hotkey = hotkey
    }
}

public struct SnippetGroup: Codable, Equatable, Sendable, Identifiable {
    public var id: String
    public var title: String
    public var enabled: Bool

    public init(id: String, title: String, enabled: Bool = true) {
        self.id = id
        self.title = title
        self.enabled = enabled
    }
}
