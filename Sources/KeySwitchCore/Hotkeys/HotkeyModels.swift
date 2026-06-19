public enum TriggerKind: String, Codable, Sendable {
    case combo = "hotkey.combo"
    case modifierTap = "hotkey.modifierTap"
    case capsLockTap = "hotkey.capsLockTap"
    case doubleTap = "hotkey.doubleTap"
}

public struct HotkeyDescriptor: Codable, Equatable, Sendable {
    public var key: String
    public var modifiers: [String]
    public var tapOnly: Bool
    public var maxTapMilliseconds: Int?

    public init(key: String, modifiers: [String] = [], tapOnly: Bool = false, maxTapMilliseconds: Int? = nil) {
        self.key = key
        self.modifiers = modifiers
        self.tapOnly = tapOnly
        self.maxTapMilliseconds = maxTapMilliseconds
    }
}

public struct Trigger: Codable, Equatable, Sendable {
    public var id: String
    public var kind: TriggerKind
    public var actionId: String
    public var enabled: Bool
    public var hotkey: HotkeyDescriptor

    public init(id: String, kind: TriggerKind, actionId: String, enabled: Bool, hotkey: HotkeyDescriptor) {
        self.id = id
        self.kind = kind
        self.actionId = actionId
        self.enabled = enabled
        self.hotkey = hotkey
    }
}
