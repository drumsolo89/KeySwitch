public enum RuleScope: String, Codable, Sendable {
    case security
    case global
    case app
    case website
    case snippetGroup
    case snippet
    case `default`
}

public enum RuleEffect: String, Codable, Sendable, CaseIterable, Identifiable {
    case allow
    case block
    case ask
    case set

    public var id: Self { self }
}

public enum RuleDecision: String, Codable, Sendable {
    case allowed
    case blocked
    case ask
}

public struct InputContext: Codable, Equatable, Sendable {
    public var activeBundleId: String?
    public var activeAppName: String?
    public var secureInputActive: Bool
    public var fieldKind: String?

    public init(
        activeBundleId: String? = nil,
        activeAppName: String? = nil,
        secureInputActive: Bool = false,
        fieldKind: String? = nil
    ) {
        self.activeBundleId = activeBundleId
        self.activeAppName = activeAppName
        self.secureInputActive = secureInputActive
        self.fieldKind = fieldKind
    }
}

public struct RuleCondition: Codable, Equatable, Sendable {
    public var type: String
    public var equals: String

    public init(type: String, equals: String) {
        self.type = type
        self.equals = equals
    }
}

public struct Rule: Codable, Equatable, Sendable, Identifiable {
    public var id: String
    public var title: String
    public var enabled: Bool
    public var priority: Int
    public var scope: RuleScope
    public var effect: RuleEffect
    public var targetModules: [String]
    public var conditions: [RuleCondition]
    public var explanation: String

    public init(
        id: String,
        title: String,
        enabled: Bool = true,
        priority: Int,
        scope: RuleScope,
        effect: RuleEffect,
        targetModules: [String],
        conditions: [RuleCondition],
        explanation: String
    ) {
        self.id = id
        self.title = title
        self.enabled = enabled
        self.priority = priority
        self.scope = scope
        self.effect = effect
        self.targetModules = targetModules
        self.conditions = conditions
        self.explanation = explanation
    }
}

public struct RuleEvaluationResult: Equatable, Sendable {
    public var decision: RuleDecision
    public var reason: String
    public var matchedRuleId: String?
    public var matchedRuleTitle: String?

    public init(decision: RuleDecision, reason: String, matchedRuleId: String? = nil, matchedRuleTitle: String? = nil) {
        self.decision = decision
        self.reason = reason
        self.matchedRuleId = matchedRuleId
        self.matchedRuleTitle = matchedRuleTitle
    }
}
