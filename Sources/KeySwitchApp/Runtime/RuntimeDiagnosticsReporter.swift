import Foundation
import KeySwitchCore

struct RuntimeDiagnosticsSnapshot: Codable {
    var runtimeMode: String
    var sessionActivity: String
    var accessibility: String
    var inputMonitoring: String
    var hotkeyMonitorRunning: Bool
    var executionMode: String
    var liveTextOperationsEnabled: Bool
    var triggerModifier: String
    var switchLayoutAfterConversion: Bool
    var snippetCount: Int
    var registeredShortcutCount: Int
    var shortcutIssueCount: Int
    var lastRouteDecision: String?
    var lastExecutionSummary: String?
    var activeAppBundleId: String?
}

@MainActor
struct RuntimeDiagnosticsReporter {
    let outputURL = URL(fileURLWithPath: NSTemporaryDirectory())
        .appendingPathComponent("keyswitch-runtime-status.json")

    func write(
        status: RuntimeStatus,
        sessionActivity: UserSessionActivity,
        monitorRunning: Bool,
        executionMode: TextExecutionMode,
        liveTextOperationsEnabled: Bool,
        hotkeySettings: HotkeyRoutingSettings,
        snippetCount: Int,
        registeredShortcutCount: Int,
        shortcutIssueCount: Int,
        lastRouteResult: HotkeyRouteResult?,
        lastExecutionResult: TextExecutionResult?,
        inputContext: InputContext?
    ) {
        let snapshot = RuntimeDiagnosticsSnapshot(
            runtimeMode: status.mode.rawValue,
            sessionActivity: sessionActivity.rawValue,
            accessibility: status.permissions.accessibility.state.rawValue,
            inputMonitoring: status.permissions.inputMonitoring.state.rawValue,
            hotkeyMonitorRunning: monitorRunning,
            executionMode: executionMode.rawValue,
            liveTextOperationsEnabled: liveTextOperationsEnabled,
            triggerModifier: hotkeySettings.triggerModifier.rawValue,
            switchLayoutAfterConversion: hotkeySettings.switchLayoutAfterConversion,
            snippetCount: snippetCount,
            registeredShortcutCount: registeredShortcutCount,
            shortcutIssueCount: shortcutIssueCount,
            lastRouteDecision: lastRouteResult?.decision.rawValue,
            lastExecutionSummary: lastExecutionResult?.summary,
            activeAppBundleId: inputContext?.activeBundleId
        )

        guard let data = try? JSONEncoder().encode(snapshot) else {
            return
        }
        try? data.write(to: outputURL, options: .atomic)
    }
}
