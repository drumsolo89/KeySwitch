import AppKit
import Foundation
import KeySwitchCore

@MainActor
struct ApplicationInstaller {
    private let fileManager = FileManager.default
    private let bundleIdentifier = "pro.jarvise.keyswitch"
    private let targetURL = URL(fileURLWithPath: "/Applications/KeySwitch.app")

    func offerInstallationIfNeeded() -> Bool {
        let sourceURL = Bundle.main.bundleURL.standardizedFileURL
        guard sourceURL.pathExtension == "app",
              sourceURL != targetURL.standardizedFileURL else {
            return false
        }

        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = "Установить KeySwitch?"
        alert.informativeText = "KeySwitch будет установлен в Applications, запущен и добавлен в объекты входа. Terminal не требуется."
        alert.addButton(withTitle: "Установить")
        alert.addButton(withTitle: "Запустить без установки")
        alert.addButton(withTitle: "Выход")

        switch alert.runModal() {
        case .alertFirstButtonReturn:
            do {
                try install(sourceURL: sourceURL)
                try scheduleRelaunch()
                NSApp.terminate(nil)
                return true
            } catch {
                showInstallationFailure(error, sourceURL: sourceURL)
                return false
            }
        case .alertThirdButtonReturn:
            NSApp.terminate(nil)
            return true
        default:
            return false
        }
    }

    private func install(sourceURL: URL) throws {
        let validator = ApplicationBundleValidator()
        if fileManager.fileExists(atPath: targetURL.path) {
            try validator.validate(
                candidateURL: sourceURL,
                referenceURL: targetURL,
                expectedBundleIdentifier: bundleIdentifier
            )
        } else {
            try validator.validateStandalone(
                candidateURL: sourceURL,
                expectedBundleIdentifier: bundleIdentifier
            )
        }

        let transactionID = UUID().uuidString
        let stagingURL = targetURL.deletingLastPathComponent()
            .appendingPathComponent(".KeySwitch.installing-\(transactionID).app")
        let previousURL = targetURL.deletingLastPathComponent()
            .appendingPathComponent(".KeySwitch.previous-\(transactionID).app")
        try fileManager.copyItem(at: sourceURL, to: stagingURL)

        if fileManager.fileExists(atPath: targetURL.path) {
            try validator.validate(
                candidateURL: stagingURL,
                referenceURL: targetURL,
                expectedBundleIdentifier: bundleIdentifier
            )
            try fileManager.moveItem(at: targetURL, to: previousURL)
        } else {
            try validator.validateStandalone(
                candidateURL: stagingURL,
                expectedBundleIdentifier: bundleIdentifier
            )
        }

        do {
            try fileManager.moveItem(at: stagingURL, to: targetURL)
        } catch {
            if fileManager.fileExists(atPath: previousURL.path) {
                try? fileManager.moveItem(at: previousURL, to: targetURL)
            }
            throw error
        }
        archivePreviousApplication(previousURL)
    }

    private func archivePreviousApplication(_ previousURL: URL) {
        guard fileManager.fileExists(atPath: previousURL.path) else {
            return
        }
        let backupRoot = fileManager.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/KeySwitch/Backups", isDirectory: true)
        try? fileManager.createDirectory(at: backupRoot, withIntermediateDirectories: true)
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd_HHmmss"
        let backupURL = backupRoot.appendingPathComponent(
            "KeySwitch-\(formatter.string(from: Date())).app",
            isDirectory: true
        )
        if (try? fileManager.copyItem(at: previousURL, to: backupURL)) != nil {
            try? fileManager.removeItem(at: previousURL)
        }
    }

    private func scheduleRelaunch() throws {
        let helperURL = targetURL.appendingPathComponent("Contents/Helpers/KeySwitchUpdater")
        guard fileManager.isExecutableFile(atPath: helperURL.path) else {
            throw ApplicationInstallationError.relaunchHelperMissing
        }
        let process = Process()
        process.executableURL = helperURL
        process.arguments = [
            "--relaunch-target", targetURL.path,
            "--wait-pid", String(ProcessInfo.processInfo.processIdentifier)
        ]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try process.run()
    }

    private func showInstallationFailure(_ error: Error, sourceURL: URL) {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "Не удалось установить KeySwitch"
        alert.informativeText = "\(error.localizedDescription)\n\nОткроется Finder: перенесите KeySwitch в Applications."
        alert.addButton(withTitle: "Открыть Finder")
        alert.runModal()
        NSWorkspace.shared.activateFileViewerSelecting([sourceURL])
    }
}

private enum ApplicationInstallationError: LocalizedError {
    case relaunchHelperMissing

    var errorDescription: String? {
        "В установленной копии отсутствует модуль безопасного перезапуска."
    }
}
