public struct RuleEngine: Sendable {
    public init() {}

    public func evaluate(action: KeySwitchAction, context: InputContext, rules: [Rule]) -> RuleEvaluationResult {
        let sortedRules = rules
            .filter(\.enabled)
            .sorted { $0.priority < $1.priority }

        for rule in sortedRules {
            guard rule.targetModules.isEmpty || rule.targetModules.contains(action.module) else {
                continue
            }
            guard matchesAll(rule.conditions, context: context, action: action) else {
                continue
            }

            switch rule.effect {
            case .block:
                return RuleEvaluationResult(
                    decision: .blocked,
                    reason: rule.explanation,
                    matchedRuleId: rule.id,
                    matchedRuleTitle: rule.title
                )
            case .ask:
                return RuleEvaluationResult(
                    decision: .ask,
                    reason: rule.explanation,
                    matchedRuleId: rule.id,
                    matchedRuleTitle: rule.title
                )
            case .allow, .set:
                continue
            }
        }

        return RuleEvaluationResult(decision: .allowed, reason: "Действие разрешено настройками по умолчанию.")
    }

    private func matchesAll(_ conditions: [RuleCondition], context: InputContext, action: KeySwitchAction) -> Bool {
        conditions.allSatisfy { condition in
            switch condition.type {
            case "input.secureInputActive":
                return String(context.secureInputActive) == condition.equals
            case "app.bundleId":
                return context.activeBundleId == condition.equals
            case "action.kind":
                return action.kind.rawValue == condition.equals
            case "module":
                return action.module == condition.equals
            case "snippet.id":
                return action.resourceId == condition.equals
            case "snippet.groupId":
                return action.resourceGroupId == condition.equals
            default:
                return false
            }
        }
    }
}
