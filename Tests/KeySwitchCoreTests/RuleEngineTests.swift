import Testing
@testable import KeySwitchCore

@Test func secureInputBlocksLayoutEngine() {
    let engine = RuleEngine()
    let action = KeySwitchAction(
        id: "act_layout_convert_last_word",
        kind: .convertLastWord,
        title: "Конвертировать последнее слово",
        module: "layout-engine"
    )
    let result = engine.evaluate(
        action: action,
        context: InputContext(secureInputActive: true),
        rules: [SystemRules.secureInputBlocksText]
    )
    #expect(result.decision == .blocked)
    #expect(result.matchedRuleId == "rul_security_secure_input_blocks_text")
}

@Test func terminalBlocksSnippetEngine() {
    let engine = RuleEngine()
    let action = KeySwitchAction(
        id: "act_snippet_insert",
        kind: .insertSnippet,
        title: "Вставить сниппет",
        module: "snippet-engine"
    )
    let result = engine.evaluate(
        action: action,
        context: InputContext(activeBundleId: "com.apple.Terminal"),
        rules: [SystemRules.terminalDisablesSnippets]
    )
    #expect(result.decision == .blocked)
    #expect(result.matchedRuleId == "rul_terminal_disable_snippets")
}

@Test func ruleCanBlockSpecificSnippet() {
    let action = KeySwitchAction(
        id: "act_snippet_insert",
        kind: .insertSnippet,
        title: "Insert",
        module: "snippet-engine",
        resourceId: "snippet.secret",
        resourceGroupId: "group.work"
    )
    let rule = Rule(
        id: "block-secret",
        title: "Block secret",
        priority: 200,
        scope: .snippet,
        effect: .block,
        targetModules: ["snippet-engine"],
        conditions: [
            RuleCondition(type: "snippet.id", equals: "snippet.secret")
        ],
        explanation: "Blocked"
    )

    let result = RuleEngine().evaluate(
        action: action,
        context: InputContext(),
        rules: [rule]
    )
    #expect(result.decision == .blocked)
    #expect(result.matchedRuleId == "block-secret")
}

@Test func ruleCanBlockSnippetGroup() {
    let action = KeySwitchAction(
        id: "act_snippet_insert",
        kind: .insertSnippet,
        title: "Insert",
        module: "snippet-engine",
        resourceId: "snippet.signature",
        resourceGroupId: "group.work"
    )
    let rule = Rule(
        id: "block-work-group",
        title: "Block work group",
        priority: 200,
        scope: .snippetGroup,
        effect: .block,
        targetModules: ["snippet-engine"],
        conditions: [
            RuleCondition(type: "snippet.groupId", equals: "group.work")
        ],
        explanation: "Blocked"
    )

    #expect(
        RuleEngine().evaluate(
            action: action,
            context: InputContext(),
            rules: [rule]
        ).decision == .blocked
    )
}
