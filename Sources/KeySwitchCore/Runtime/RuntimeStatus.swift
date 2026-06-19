public enum RuntimeMode: String, Codable, Sendable {
    case stopped
    case degraded
    case ready
    case paused
}

public struct RuntimeStatus: Codable, Equatable, Sendable {
    public var mode: RuntimeMode
    public var summary: String
    public var permissions: PermissionSnapshot

    public init(mode: RuntimeMode, summary: String, permissions: PermissionSnapshot) {
        self.mode = mode
        self.summary = summary
        self.permissions = permissions
    }
}
