public enum AuditEventKind: String, Codable, Sendable {
    case hotkeyDetected = "hotkey.detected"
    case actionRequested = "action.requested"
    case ruleEvaluated = "rule.evaluated"
    case actionExecuted = "action.executed"
    case actionBlocked = "action.blocked"
    case actionFailed = "action.failed"
    case undoExecuted = "undo.executed"
    case permissionMissing = "permission.missing"
    case secureInputDetected = "secureInput.detected"
}

public struct AuditEvent: Codable, Equatable, Sendable {
    public var id: String
    public var eventKind: AuditEventKind
    public var actionId: String?
    public var triggerId: String?
    public var ruleId: String?
    public var appBundleId: String?
    public var module: String
    public var safeSummary: String

    public init(
        id: String,
        eventKind: AuditEventKind,
        actionId: String? = nil,
        triggerId: String? = nil,
        ruleId: String? = nil,
        appBundleId: String? = nil,
        module: String,
        safeSummary: String
    ) {
        self.id = id
        self.eventKind = eventKind
        self.actionId = actionId
        self.triggerId = triggerId
        self.ruleId = ruleId
        self.appBundleId = appBundleId
        self.module = module
        self.safeSummary = safeSummary
    }
}
