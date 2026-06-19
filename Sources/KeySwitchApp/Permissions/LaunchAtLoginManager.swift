import Foundation
import ServiceManagement

@MainActor
struct LaunchAtLoginManager {
    private let label = "pro.jarvise.keyswitch"

    var fallbackPlistURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/LaunchAgents")
            .appendingPathComponent("\(label).plist")
    }

    func setEnabled(_ enabled: Bool) throws {
        if enabled {
            do {
                try SMAppService.mainApp.register()
            } catch {
                try installFallback()
                return
            }
            if SMAppService.mainApp.status != .enabled {
                try installFallback()
            } else {
                try? uninstallFallback()
            }
        } else {
            try? SMAppService.mainApp.unregister()
            try uninstallFallback()
        }
    }

    func isEnabled() -> Bool {
        SMAppService.mainApp.status == .enabled || fallbackIsLoaded()
    }

    func usesFallback() -> Bool {
        SMAppService.mainApp.status != .enabled && fallbackIsLoaded()
    }

    private func installFallback() throws {
        let appPath = Bundle.main.bundlePath
        guard appPath.hasSuffix(".app") else {
            throw LaunchAtLoginError.appBundleRequired
        }

        let executable = URL(fileURLWithPath: appPath)
            .appendingPathComponent("Contents/MacOS/KeySwitch")
            .path
        let plist: [String: Any] = [
            "Label": label,
            "ProgramArguments": [executable],
            "RunAtLoad": true,
            "ProcessType": "Interactive"
        ]
        let data = try PropertyListSerialization.data(
            fromPropertyList: plist,
            format: .xml,
            options: 0
        )

        try FileManager.default.createDirectory(
            at: fallbackPlistURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try data.write(to: fallbackPlistURL, options: .atomic)

        _ = runLaunchctl(["bootout", domain, fallbackPlistURL.path])
        let result = runLaunchctl(["bootstrap", domain, fallbackPlistURL.path])
        guard result == 0 else {
            throw LaunchAtLoginError.launchctlFailed(result)
        }
        _ = runLaunchctl(["enable", "\(domain)/\(label)"])
    }

    private func uninstallFallback() throws {
        _ = runLaunchctl(["bootout", domain, fallbackPlistURL.path])
        if FileManager.default.fileExists(atPath: fallbackPlistURL.path) {
            try FileManager.default.removeItem(at: fallbackPlistURL)
        }
    }

    private func fallbackIsLoaded() -> Bool {
        runLaunchctl(["print", "\(domain)/\(label)"]) == 0
    }

    private var domain: String {
        "gui/\(getuid())"
    }

    @discardableResult
    private func runLaunchctl(_ arguments: [String]) -> Int32 {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/launchctl")
        process.arguments = arguments
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        do {
            try process.run()
            process.waitUntilExit()
            return process.terminationStatus
        } catch {
            return -1
        }
    }
}

private enum LaunchAtLoginError: LocalizedError {
    case appBundleRequired
    case launchctlFailed(Int32)

    var errorDescription: String? {
        switch self {
        case .appBundleRequired:
            "Launch at Login требует установленный KeySwitch.app."
        case .launchctlFailed(let status):
            "launchctl завершился с кодом \(status)."
        }
    }
}
