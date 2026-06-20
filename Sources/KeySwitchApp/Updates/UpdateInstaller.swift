import AppKit
import Foundation
import KeySwitchCore

struct PreparedUpdate: Sendable {
    let candidateURL: URL
    let version: String
}

struct UpdateInstaller: Sendable {
    private let bundleIdentifier = "pro.jarvise.keyswitch"

    func prepare(
        archiveURL: URL,
        version: String,
        currentBundleURL: URL
    ) throws -> PreparedUpdate {
        let fileManager = FileManager.default
        let pendingRoot = fileManager.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/KeySwitch/Pending", isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try fileManager.createDirectory(at: pendingRoot, withIntermediateDirectories: true)
        do {
            try extractArchive(archiveURL, to: pendingRoot)
            guard let candidateURL = findCandidate(in: pendingRoot) else {
                throw UpdateInstallationError.applicationMissing
            }
            try ApplicationBundleValidator().validate(
                candidateURL: candidateURL,
                referenceURL: currentBundleURL,
                expectedBundleIdentifier: bundleIdentifier,
                expectedVersion: version
            )
            return PreparedUpdate(candidateURL: candidateURL, version: version)
        } catch {
            try? fileManager.removeItem(at: pendingRoot)
            throw error
        }
    }

    @MainActor
    func launch(_ update: PreparedUpdate) async throws {
        let currentBundleURL = Bundle.main.bundleURL.standardizedFileURL
        guard currentBundleURL.pathExtension == "app",
              currentBundleURL.path.hasPrefix("/Applications/") else {
            throw UpdateInstallationError.applicationNotInstalled
        }
        let helperURL = currentBundleURL
            .appendingPathComponent("Contents/Helpers/KeySwitchUpdater")
        guard FileManager.default.isExecutableFile(atPath: helperURL.path) else {
            throw UpdateInstallationError.helperMissing
        }

        let readyURL = update.candidateURL.deletingLastPathComponent()
            .appendingPathComponent(".updater-ready")
        try? FileManager.default.removeItem(at: readyURL)
        let logRoot = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Logs/KeySwitch", isDirectory: true)
        try? FileManager.default.createDirectory(at: logRoot, withIntermediateDirectories: true)
        let logURL = logRoot.appendingPathComponent("updater.log")
        FileManager.default.createFile(atPath: logURL.path, contents: nil)
        let logHandle = try FileHandle(forWritingTo: logURL)

        let process = Process()
        process.executableURL = helperURL
        process.arguments = [
            "--candidate", update.candidateURL.path,
            "--target", currentBundleURL.path,
            "--version", update.version,
            "--ready-file", readyURL.path,
            "--wait-pid", String(ProcessInfo.processInfo.processIdentifier)
        ]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = logHandle
        try process.run()
        let deadline = Date().addingTimeInterval(15)
        while !FileManager.default.fileExists(atPath: readyURL.path), Date() < deadline {
            if !process.isRunning {
                try? logHandle.close()
                throw UpdateInstallationError.helperPreparationFailed
            }
            try await Task.sleep(for: .milliseconds(100))
        }
        guard FileManager.default.fileExists(atPath: readyURL.path) else {
            process.terminate()
            try? logHandle.close()
            throw UpdateInstallationError.helperPreparationTimedOut
        }
        NSApp.terminate(nil)
    }

    private func extractArchive(_ archiveURL: URL, to destinationURL: URL) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
        process.arguments = ["-x", "-k", archiveURL.path, destinationURL.path]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try process.run()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else {
            throw UpdateInstallationError.extractionFailed(process.terminationStatus)
        }
    }

    private func findCandidate(in rootURL: URL) -> URL? {
        let direct = rootURL.appendingPathComponent("KeySwitch.app", isDirectory: true)
        if FileManager.default.fileExists(atPath: direct.path) {
            return direct
        }
        guard let enumerator = FileManager.default.enumerator(
            at: rootURL,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) else {
            return nil
        }
        for case let url as URL in enumerator where url.lastPathComponent == "KeySwitch.app" {
            return url
        }
        return nil
    }
}

enum UpdateInstallationError: LocalizedError {
    case applicationMissing
    case applicationNotInstalled
    case helperMissing
    case helperPreparationFailed
    case helperPreparationTimedOut
    case extractionFailed(Int32)

    var errorDescription: String? {
        switch self {
        case .applicationMissing:
            "Архив обновления не содержит KeySwitch.app."
        case .applicationNotInstalled:
            "Сначала установите KeySwitch в Applications."
        case .helperMissing:
            "В приложении отсутствует проверенный модуль обновления."
        case .helperPreparationFailed:
            "Модуль обновления отклонил пакет до остановки KeySwitch."
        case .helperPreparationTimedOut:
            "Модуль обновления не подготовил установку вовремя."
        case .extractionFailed(let status):
            "Не удалось распаковать обновление (код \(status))."
        }
    }
}
