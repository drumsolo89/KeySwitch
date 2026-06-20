public enum UserSessionActivity: String, Codable, Sendable {
    case active
    case inactive
}

public struct SessionRuntimePolicy: Sendable {
    public init() {}

    public func acceptsGlobalInput(
        runtimeMode: RuntimeMode,
        sessionActivity: UserSessionActivity
    ) -> Bool {
        runtimeMode == .ready && sessionActivity == .active
    }
}
