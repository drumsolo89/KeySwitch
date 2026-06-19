public struct AppProfile: Codable, Equatable, Sendable, Identifiable {
    public var id: String
    public var bundleIdentifier: String
    public var displayName: String
    public var layoutConversionEnabled: Bool
    public var snippetsEnabled: Bool

    public init(
        id: String,
        bundleIdentifier: String,
        displayName: String,
        layoutConversionEnabled: Bool = true,
        snippetsEnabled: Bool = true
    ) {
        self.id = id
        self.bundleIdentifier = bundleIdentifier
        self.displayName = displayName
        self.layoutConversionEnabled = layoutConversionEnabled
        self.snippetsEnabled = snippetsEnabled
    }

    public func rules() -> [Rule] {
        var result: [Rule] = []
        if !layoutConversionEnabled {
            result.append(
                Rule(
                    id: "\(id).layout",
                    title: "Отключить конвертацию в \(displayName)",
                    priority: 120,
                    scope: .app,
                    effect: .block,
                    targetModules: ["layout-engine"],
                    conditions: [
                        RuleCondition(type: "app.bundleId", equals: bundleIdentifier)
                    ],
                    explanation: "Конвертация отключена профилем приложения \(displayName)."
                )
            )
        }
        if !snippetsEnabled {
            result.append(
                Rule(
                    id: "\(id).snippets",
                    title: "Отключить сниппеты в \(displayName)",
                    priority: 120,
                    scope: .app,
                    effect: .block,
                    targetModules: ["snippet-engine"],
                    conditions: [
                        RuleCondition(type: "app.bundleId", equals: bundleIdentifier)
                    ],
                    explanation: "Сниппеты отключены профилем приложения \(displayName)."
                )
            )
        }
        return result
    }
}
