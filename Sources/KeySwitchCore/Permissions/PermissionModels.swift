public enum PermissionKind: String, Codable, Sendable, CaseIterable {
    case accessibility
    case inputMonitoring
    case launchAtLogin
}

public enum PermissionState: String, Codable, Sendable {
    case granted
    case deniedOrMissing
    case notAvailable
    case unknown
}

public struct PermissionCheckResult: Codable, Equatable, Sendable {
    public var kind: PermissionKind
    public var state: PermissionState
    public var title: String
    public var detail: String
    public var canOpenSystemSettings: Bool

    public init(
        kind: PermissionKind,
        state: PermissionState,
        title: String,
        detail: String,
        canOpenSystemSettings: Bool
    ) {
        self.kind = kind
        self.state = state
        self.title = title
        self.detail = detail
        self.canOpenSystemSettings = canOpenSystemSettings
    }
}

public struct PermissionSnapshot: Codable, Equatable, Sendable {
    public var accessibility: PermissionCheckResult
    public var inputMonitoring: PermissionCheckResult
    public var launchAtLogin: PermissionCheckResult

    public init(
        accessibility: PermissionCheckResult,
        inputMonitoring: PermissionCheckResult,
        launchAtLogin: PermissionCheckResult
    ) {
        self.accessibility = accessibility
        self.inputMonitoring = inputMonitoring
        self.launchAtLogin = launchAtLogin
    }

    public var hasRuntimeMinimum: Bool {
        accessibility.state == .granted && inputMonitoring.state == .granted
    }
}
