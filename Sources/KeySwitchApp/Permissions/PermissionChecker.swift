@preconcurrency import ApplicationServices
import AppKit
import CoreGraphics
import KeySwitchCore
import ServiceManagement

@MainActor
struct PermissionChecker {
    private let launchAtLoginManager = LaunchAtLoginManager()

    func snapshot() -> PermissionSnapshot {
        PermissionSnapshot(
            accessibility: accessibilityStatus(),
            inputMonitoring: inputMonitoringStatus(),
            launchAtLogin: launchAtLoginStatus()
        )
    }

    func openAccessibilitySettings() {
        openSettings(path: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")
    }

    func openInputMonitoringSettings() {
        openSettings(path: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent")
    }

    func openLoginItemsSettings() {
        openSettings(path: "x-apple.systempreferences:com.apple.LoginItems-Settings.extension")
    }

    func requestAccessibilityAccess() -> Bool {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        return AXIsProcessTrustedWithOptions(options)
    }

    func requestInputMonitoringAccess() -> Bool {
        CGRequestListenEventAccess()
    }

    func setLaunchAtLoginEnabled(_ enabled: Bool) -> PermissionCheckResult {
        guard Bundle.main.bundlePath.hasSuffix(".app") else {
            return launchAtLoginStatus()
        }

        do {
            try launchAtLoginManager.setEnabled(enabled)
        } catch {
            return PermissionCheckResult(
                kind: .launchAtLogin,
                state: .deniedOrMissing,
                title: "Запуск при входе",
                detail: "Не удалось изменить Launch at Login: \(error.localizedDescription)",
                canOpenSystemSettings: false
            )
        }

        return launchAtLoginStatus()
    }

    private func accessibilityStatus() -> PermissionCheckResult {
        let trusted = AXIsProcessTrusted()
        return PermissionCheckResult(
            kind: .accessibility,
            state: trusted ? .granted : .deniedOrMissing,
            title: "Accessibility",
            detail: trusted
                ? "Разрешение выдано. KeySwitch может управлять активным приложением."
                : "Нужно разрешение Accessibility для замены текста и диагностики.",
            canOpenSystemSettings: true
        )
    }

    private func inputMonitoringStatus() -> PermissionCheckResult {
        let granted = CGPreflightListenEventAccess()

        return PermissionCheckResult(
            kind: .inputMonitoring,
            state: granted ? .granted : .deniedOrMissing,
            title: "Input Monitoring",
            detail: !granted
                ? "Нужно разрешение Input Monitoring для глобальных hotkeys и буфера последнего слова."
                : "Разрешение выдано. KeySwitch может проверять глобальные keyboard events.",
            canOpenSystemSettings: true
        )
    }

    private func launchAtLoginStatus() -> PermissionCheckResult {
        let isAppBundle = Bundle.main.bundlePath.hasSuffix(".app")
        if isAppBundle {
            if launchAtLoginManager.isEnabled() {
                return PermissionCheckResult(
                    kind: .launchAtLogin,
                    state: .granted,
                    title: "Запуск при входе",
                    detail: launchAtLoginManager.usesFallback()
                        ? "Включен для установленного KeySwitch.app через совместимый LaunchAgent."
                        : "Launch at Login включен для KeySwitch.app.",
                    canOpenSystemSettings: false
                )
            }

            let status = SMAppService.mainApp.status
            let state: PermissionState
            let detail: String

            switch status {
            case .enabled:
                state = .granted
                detail = "Launch at Login включен для KeySwitch.app."
            case .notRegistered:
                state = .deniedOrMissing
                detail = "Launch at Login выключен для KeySwitch.app."
            case .requiresApproval:
                state = .deniedOrMissing
                detail = "Launch at Login требует подтверждения в системных настройках."
            case .notFound:
                state = .deniedOrMissing
                detail = "Launch at Login item не найден."
            @unknown default:
                state = .unknown
                detail = "Неизвестный статус Launch at Login."
            }

            return PermissionCheckResult(
                kind: .launchAtLogin,
                state: state,
                title: "Запуск при входе",
                detail: detail,
                canOpenSystemSettings: status == .requiresApproval
            )
        }

        return PermissionCheckResult(
            kind: .launchAtLogin,
            state: .notAvailable,
            title: "Запуск при входе",
            detail: "Сейчас запущен development executable. Автозапуск будет доступен после сборки .app bundle.",
            canOpenSystemSettings: false
        )
    }

    private func openSettings(path: String) {
        guard let url = URL(string: path) else {
            return
        }
        NSWorkspace.shared.open(url)
    }
}
