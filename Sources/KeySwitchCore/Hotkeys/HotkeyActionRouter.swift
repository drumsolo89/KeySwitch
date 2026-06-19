public enum HotkeyRouteDecision: String, Codable, Sendable {
    case ignored
    case blocked
    case routed
}

public struct HotkeyRoutingSettings: Codable, Equatable, Sendable {
    public var controlTapConvertsLastWord: Bool
    public var triggerModifier: ModifierKey
    public var convertSelection: Bool
    public var convertCompletedWord: Bool
    public var switchLayoutAfterConversion: Bool
    public var upperCaseHotkey: HotkeyDescriptor?
    public var lowerCaseHotkey: HotkeyDescriptor?
    public var toggleCaseHotkey: HotkeyDescriptor?

    public init(
        controlTapConvertsLastWord: Bool = true,
        triggerModifier: ModifierKey = .control,
        convertSelection: Bool = true,
        convertCompletedWord: Bool = true,
        switchLayoutAfterConversion: Bool = true,
        upperCaseHotkey: HotkeyDescriptor? = nil,
        lowerCaseHotkey: HotkeyDescriptor? = nil,
        toggleCaseHotkey: HotkeyDescriptor? = nil
    ) {
        self.controlTapConvertsLastWord = controlTapConvertsLastWord
        self.triggerModifier = triggerModifier
        self.convertSelection = convertSelection
        self.convertCompletedWord = convertCompletedWord
        self.switchLayoutAfterConversion = switchLayoutAfterConversion
        self.upperCaseHotkey = upperCaseHotkey
        self.lowerCaseHotkey = lowerCaseHotkey
        self.toggleCaseHotkey = toggleCaseHotkey
    }
}

public struct HotkeyRouteResult: Equatable, Sendable {
    public var decision: HotkeyRouteDecision
    public var action: KeySwitchAction?
    public var reason: String
    public var requiresConfirmation: Bool
    public var auditEvents: [AuditEvent]

    public init(
        decision: HotkeyRouteDecision,
        action: KeySwitchAction? = nil,
        reason: String,
        requiresConfirmation: Bool = false,
        auditEvents: [AuditEvent] = []
    ) {
        self.decision = decision
        self.action = action
        self.reason = reason
        self.requiresConfirmation = requiresConfirmation
        self.auditEvents = auditEvents
    }
}

public struct HotkeyActionRouter: Sendable {
    private let ruleEngine: RuleEngine

    public init(ruleEngine: RuleEngine = RuleEngine()) {
        self.ruleEngine = ruleEngine
    }

    public func route(
        detection: HotkeyDetection,
        settings: HotkeyRoutingSettings,
        runtimeStatus: RuntimeStatus,
        context: InputContext,
        rules: [Rule]
    ) -> HotkeyRouteResult {
        let detectedAudit = AuditEvent(
            id: "aud_hotkey_detected",
            eventKind: .hotkeyDetected,
            triggerId: "trg_ctrl_tap_convert_last_word",
            appBundleId: context.activeBundleId,
            module: "hotkey-engine",
            safeSummary: "Single \(detection.modifier.rawValue) tap detected."
        )

        guard runtimeStatus.mode == .ready else {
            return HotkeyRouteResult(
                decision: .blocked,
                reason: "Runtime не готов: \(runtimeStatus.summary)",
                auditEvents: [detectedAudit]
            )
        }

        guard detection.modifier == settings.triggerModifier else {
            return HotkeyRouteResult(
                decision: .ignored,
                reason: "Hotkey не связан с действием MVP-1.",
                auditEvents: [detectedAudit]
            )
        }

        guard settings.controlTapConvertsLastWord else {
            return HotkeyRouteResult(
                decision: .ignored,
                reason: "Modifier tap для конвертации текста выключен.",
                auditEvents: [detectedAudit]
            )
        }

        let action = KeySwitchAction(
            id: "act_layout_convert_last_word",
            kind: .convertLastWord,
            title: "Конвертировать текст в активном поле",
            module: "layout-engine",
            enabled: true,
            safetyLevel: .normal,
            undoable: true
        )

        let evaluation = ruleEngine.evaluate(action: action, context: context, rules: rules)
        if evaluation.decision == .blocked {
            let blockedAudit = AuditEvent(
                id: "aud_hotkey_action_blocked",
                eventKind: .actionBlocked,
                actionId: action.id,
                triggerId: "trg_ctrl_tap_convert_last_word",
                ruleId: evaluation.matchedRuleId,
                appBundleId: context.activeBundleId,
                module: action.module,
                safeSummary: evaluation.reason
            )
            return HotkeyRouteResult(
                decision: .blocked,
                action: action,
                reason: evaluation.reason,
                auditEvents: [detectedAudit, blockedAudit]
            )
        }

        let requestedAudit = AuditEvent(
            id: "aud_hotkey_action_requested",
            eventKind: .actionRequested,
            actionId: action.id,
            triggerId: "trg_ctrl_tap_convert_last_word",
            appBundleId: context.activeBundleId,
            module: action.module,
            safeSummary: "\(detection.modifier.rawValue) tap routed to text conversion."
        )

        return HotkeyRouteResult(
            decision: .routed,
            action: action,
            reason: evaluation.decision == .ask
                ? evaluation.reason
                : "\(detection.modifier.rawValue) tap направлен на действие: \(action.title).",
            requiresConfirmation: evaluation.decision == .ask,
            auditEvents: [detectedAudit, requestedAudit]
        )
    }
}
