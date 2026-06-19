public enum SystemRules {
    public static let secureInputBlocksText = Rule(
        id: "rul_security_secure_input_blocks_text",
        title: "Secure Input: отключить обработку текста",
        priority: 10,
        scope: .security,
        effect: .block,
        targetModules: ["layout-engine", "snippet-engine"],
        conditions: [
            RuleCondition(type: "input.secureInputActive", equals: "true")
        ],
        explanation: "macOS Secure Input активен, KeySwitch не читает и не изменяет ввод."
    )

    public static let terminalDisablesSnippets = Rule(
        id: "rul_terminal_disable_snippets",
        title: "Отключить сниппеты в Terminal",
        priority: 210,
        scope: .app,
        effect: .block,
        targetModules: ["snippet-engine"],
        conditions: [
            RuleCondition(type: "app.bundleId", equals: "com.apple.Terminal")
        ],
        explanation: "Terminal находится в осторожном профиле, сниппеты отключены."
    )
}
