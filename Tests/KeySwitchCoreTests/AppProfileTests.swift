import Testing
@testable import KeySwitchCore

@Test func appProfileBuildsModuleSpecificBlockingRules() {
    let profile = AppProfile(
        id: "profile",
        bundleIdentifier: "com.example.app",
        displayName: "Example",
        layoutConversionEnabled: false,
        snippetsEnabled: false
    )
    let rules = profile.rules()

    #expect(rules.count == 2)
    #expect(rules.contains { $0.targetModules == ["layout-engine"] })
    #expect(rules.contains { $0.targetModules == ["snippet-engine"] })
}

@Test func enabledAppProfileDoesNotAddRules() {
    let profile = AppProfile(
        id: "profile",
        bundleIdentifier: "com.example.app",
        displayName: "Example"
    )
    #expect(profile.rules().isEmpty)
}
