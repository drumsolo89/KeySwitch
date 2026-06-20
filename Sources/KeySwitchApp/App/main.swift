import AppKit
import Foundation
import KeySwitchCore

if CommandLine.arguments.contains("--launch-at-login-status") {
    let result = PermissionChecker().snapshot().launchAtLogin
    print(result.state.rawValue)
    print(result.detail)
    exit(result.state == .granted ? 0 : 1)
}

if CommandLine.arguments.contains("--enable-launch-at-login") {
    let result = PermissionChecker().setLaunchAtLoginEnabled(true)
    print(result.state.rawValue)
    print(result.detail)
    exit(result.state == .granted ? 0 : 1)
}

if CommandLine.arguments.contains("--disable-launch-at-login") {
    let result = PermissionChecker().setLaunchAtLoginEnabled(false)
    print(result.state.rawValue)
    print(result.detail)
    exit(result.state == .deniedOrMissing ? 0 : 1)
}

if CommandLine.arguments.contains("--smoke-shortcuts-install") {
    let defaults = UserDefaults.standard
    let snippetStore = SnippetStore(userDefaults: defaults)
    var snippets = snippetStore.load()
    snippets.removeAll { $0.id == "keyswitch.smoke.snippet" }
    snippets.append(
        Snippet(
            id: "keyswitch.smoke.snippet",
            title: "KeySwitch Smoke",
            body: "SNIPPET_OK",
            insertionMode: .paste,
            hotkey: HotkeyDescriptor(
                key: "9",
                modifiers: ["control", "option"]
            )
        )
    )
    snippetStore.save(snippets)

    let settingsKey = "keyswitch.hotkeyRoutingSettings.v2"
    let backupKey = "keyswitch.smoke.hotkeySettings.backup"
    let hadValueKey = "keyswitch.smoke.hotkeySettings.hadValue"
    let currentData = defaults.data(forKey: settingsKey)
    defaults.set(currentData != nil, forKey: hadValueKey)
    if let currentData {
        defaults.set(currentData, forKey: backupKey)
    }
    var settings = currentData.flatMap {
        try? JSONDecoder().decode(HotkeyRoutingSettings.self, from: $0)
    } ?? HotkeyRoutingSettings()
    settings.toggleCaseHotkey = HotkeyDescriptor(
        key: "8",
        modifiers: ["control", "option"]
    )
    defaults.set(
        try! JSONEncoder().encode(settings),
        forKey: settingsKey
    )
    print("smoke shortcuts installed")
    exit(0)
}

if CommandLine.arguments.contains("--smoke-shortcuts-remove") {
    let defaults = UserDefaults.standard
    let snippetStore = SnippetStore(userDefaults: defaults)
    snippetStore.save(
        snippetStore.load().filter { $0.id != "keyswitch.smoke.snippet" }
    )
    let settingsKey = "keyswitch.hotkeyRoutingSettings.v2"
    let backupKey = "keyswitch.smoke.hotkeySettings.backup"
    let hadValueKey = "keyswitch.smoke.hotkeySettings.hadValue"
    if defaults.bool(forKey: hadValueKey),
       let backup = defaults.data(forKey: backupKey) {
        defaults.set(backup, forKey: settingsKey)
    } else {
        defaults.removeObject(forKey: settingsKey)
    }
    defaults.removeObject(forKey: backupKey)
    defaults.removeObject(forKey: hadValueKey)
    print("smoke shortcuts removed")
    exit(0)
}

let instanceLock = ApplicationInstanceLock()
guard instanceLock.acquire() else {
    exit(0)
}

let app = NSApplication.shared
let delegate = KeySwitchAppDelegate(instanceLock: instanceLock)
app.delegate = delegate
app.run()
