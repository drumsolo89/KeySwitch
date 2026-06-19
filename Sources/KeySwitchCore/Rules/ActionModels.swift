public enum ActionKind: String, Codable, Sendable {
    case convertLastWord = "layout.convertLastWord"
    case convertCompletedWord = "layout.convertCompletedWord"
    case convertSelection = "layout.convertSelection"
    case switchInputSource = "layout.switchInputSource"
    case upperCase = "case.upper"
    case lowerCase = "case.lower"
    case toggleCase = "case.toggle"
    case insertSnippet = "snippet.insert"
    case undoLastAction = "keyswitch.undoLastAction"
}

public enum SafetyLevel: String, Codable, Sendable {
    case normal
    case sensitive
    case destructive
}

public struct KeySwitchAction: Codable, Equatable, Sendable {
    public var id: String
    public var kind: ActionKind
    public var title: String
    public var module: String
    public var enabled: Bool
    public var safetyLevel: SafetyLevel
    public var undoable: Bool
    public var resourceId: String?
    public var resourceGroupId: String?

    public init(
        id: String,
        kind: ActionKind,
        title: String,
        module: String,
        enabled: Bool = true,
        safetyLevel: SafetyLevel = .normal,
        undoable: Bool = true,
        resourceId: String? = nil,
        resourceGroupId: String? = nil
    ) {
        self.id = id
        self.kind = kind
        self.title = title
        self.module = module
        self.enabled = enabled
        self.safetyLevel = safetyLevel
        self.undoable = undoable
        self.resourceId = resourceId
        self.resourceGroupId = resourceGroupId
    }
}
