import Testing
@testable import KeySwitchCore

@Test func routesControlTapToConvertLastWordWhenReady() {
    let router = HotkeyActionRouter()
    let result = router.route(
        detection: HotkeyDetection(modifier: .control, durationMilliseconds: 120),
        settings: HotkeyRoutingSettings(controlTapConvertsLastWord: true),
        runtimeStatus: readyRuntimeStatus(),
        context: InputContext(activeBundleId: "com.apple.TextEdit"),
        rules: []
    )

    #expect(result.decision == .routed)
    #expect(result.action?.kind == .convertLastWord)
    #expect(result.auditEvents.map(\.eventKind) == [.hotkeyDetected, .actionRequested])
}

@Test func ignoresControlTapWhenSettingDisabled() {
    let router = HotkeyActionRouter()
    let result = router.route(
        detection: HotkeyDetection(modifier: .control, durationMilliseconds: 120),
        settings: HotkeyRoutingSettings(controlTapConvertsLastWord: false),
        runtimeStatus: readyRuntimeStatus(),
        context: InputContext(activeBundleId: "com.apple.TextEdit"),
        rules: []
    )

    #expect(result.decision == .ignored)
    #expect(result.action == nil)
}

@Test func blocksControlTapWhenRuntimeIsDegraded() {
    let router = HotkeyActionRouter()
    let result = router.route(
        detection: HotkeyDetection(modifier: .control, durationMilliseconds: 120),
        settings: HotkeyRoutingSettings(controlTapConvertsLastWord: true),
        runtimeStatus: degradedRuntimeStatus(),
        context: InputContext(activeBundleId: "com.apple.TextEdit"),
        rules: []
    )

    #expect(result.decision == .blocked)
    #expect(result.action == nil)
}

@Test func blocksRoutedActionByRule() {
    let router = HotkeyActionRouter()
    let rule = Rule(
        id: "rul_block_layout_textedit",
        title: "Block layout in TextEdit",
        priority: 100,
        scope: .app,
        effect: .block,
        targetModules: ["layout-engine"],
        conditions: [
            RuleCondition(type: "app.bundleId", equals: "com.apple.TextEdit")
        ],
        explanation: "Layout conversion disabled in TextEdit."
    )
    let result = router.route(
        detection: HotkeyDetection(modifier: .control, durationMilliseconds: 120),
        settings: HotkeyRoutingSettings(controlTapConvertsLastWord: true),
        runtimeStatus: readyRuntimeStatus(),
        context: InputContext(activeBundleId: "com.apple.TextEdit"),
        rules: [rule]
    )

    #expect(result.decision == .blocked)
    #expect(result.action?.kind == .convertLastWord)
    #expect(result.auditEvents.map(\.eventKind) == [.hotkeyDetected, .actionBlocked])
}

@Test func askRuleRoutesActionWithConfirmationRequirement() {
    let rule = Rule(
        id: "ask-layout",
        title: "Ask",
        priority: 100,
        scope: .app,
        effect: .ask,
        targetModules: ["layout-engine"],
        conditions: [
            RuleCondition(type: "app.bundleId", equals: "com.apple.TextEdit")
        ],
        explanation: "Confirm"
    )
    let result = HotkeyActionRouter().route(
        detection: HotkeyDetection(modifier: .control, durationMilliseconds: 100),
        settings: HotkeyRoutingSettings(),
        runtimeStatus: readyRuntimeStatus(),
        context: InputContext(activeBundleId: "com.apple.TextEdit"),
        rules: [rule]
    )

    #expect(result.decision == .routed)
    #expect(result.requiresConfirmation)
}

@Test func routesOnlyConfiguredModifier() {
    let router = HotkeyActionRouter()
    let settings = HotkeyRoutingSettings(triggerModifier: .option)

    let controlResult = router.route(
        detection: HotkeyDetection(modifier: .control, durationMilliseconds: 100),
        settings: settings,
        runtimeStatus: readyRuntimeStatus(),
        context: InputContext(activeBundleId: "com.apple.TextEdit"),
        rules: []
    )
    let optionResult = router.route(
        detection: HotkeyDetection(modifier: .option, durationMilliseconds: 100),
        settings: settings,
        runtimeStatus: readyRuntimeStatus(),
        context: InputContext(activeBundleId: "com.apple.TextEdit"),
        rules: []
    )

    #expect(controlResult.decision == .ignored)
    #expect(optionResult.decision == .routed)
}

private func readyRuntimeStatus() -> RuntimeStatus {
    RuntimeStatus(
        mode: .ready,
        summary: "ready",
        permissions: permissionSnapshot(accessibility: .granted, inputMonitoring: .granted)
    )
}

private func degradedRuntimeStatus() -> RuntimeStatus {
    RuntimeStatus(
        mode: .degraded,
        summary: "missing permissions",
        permissions: permissionSnapshot(accessibility: .deniedOrMissing, inputMonitoring: .deniedOrMissing)
    )
}

private func permissionSnapshot(accessibility: PermissionState, inputMonitoring: PermissionState) -> PermissionSnapshot {
    PermissionSnapshot(
        accessibility: PermissionCheckResult(
            kind: .accessibility,
            state: accessibility,
            title: "Accessibility",
            detail: "",
            canOpenSystemSettings: true
        ),
        inputMonitoring: PermissionCheckResult(
            kind: .inputMonitoring,
            state: inputMonitoring,
            title: "Input Monitoring",
            detail: "",
            canOpenSystemSettings: true
        ),
        launchAtLogin: PermissionCheckResult(
            kind: .launchAtLogin,
            state: .notAvailable,
            title: "Launch at Login",
            detail: "",
            canOpenSystemSettings: false
        )
    )
}
