import Darwin
import Foundation
import KeySwitchCore

private let bundleIdentifier = "pro.jarvise.keyswitch"
private let shouldRelaunch = !CommandLine.arguments.contains("--no-relaunch")

private func argument(named name: String) -> String? {
    guard let index = CommandLine.arguments.firstIndex(of: name),
          CommandLine.arguments.indices.contains(index + 1) else {
        return nil
    }
    return CommandLine.arguments[index + 1]
}

private func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("KeySwitch updater: \(message)\n".utf8))
    exit(1)
}

private func waitForExit(of pid: Int32, timeout: TimeInterval = 30) -> Bool {
    let deadline = Date().addingTimeInterval(timeout)
    while kill(pid, 0) == 0, Date() < deadline {
        usleep(100_000)
    }
    return kill(pid, 0) != 0
}

if let relaunchPath = argument(named: "--relaunch-target"),
   let pidValue = argument(named: "--wait-pid"),
   let pid = Int32(pidValue) {
    let relaunchURL = URL(fileURLWithPath: relaunchPath).standardizedFileURL
    do {
        try ApplicationBundleValidator().validateStandalone(
            candidateURL: relaunchURL,
            expectedBundleIdentifier: bundleIdentifier
        )
        guard waitForExit(of: pid) else {
            fail("application did not terminate before relaunch")
        }
        if shouldRelaunch {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/open")
            process.arguments = [relaunchURL.path]
            try process.run()
        }
        exit(0)
    } catch {
        fail(error.localizedDescription)
    }
}

guard let candidatePath = argument(named: "--candidate"),
      let targetPath = argument(named: "--target"),
      let version = argument(named: "--version"),
      let readyPath = argument(named: "--ready-file"),
      let pidValue = argument(named: "--wait-pid"),
let pid = Int32(pidValue) else {
    fail("missing required arguments")
}

let fileManager = FileManager.default
let candidateURL = URL(fileURLWithPath: candidatePath).standardizedFileURL
let targetURL = URL(fileURLWithPath: targetPath).standardizedFileURL
let parentURL = targetURL.deletingLastPathComponent()
let transactionID = UUID().uuidString
let stagedURL = parentURL.appendingPathComponent(".KeySwitch.installing-\(transactionID).app")
let previousURL = parentURL.appendingPathComponent(".KeySwitch.previous-\(transactionID).app")
let readyURL = URL(fileURLWithPath: readyPath).standardizedFileURL
let validator = ApplicationBundleValidator()

do {
    try validator.validate(
        candidateURL: candidateURL,
        referenceURL: targetURL,
        expectedBundleIdentifier: bundleIdentifier,
        expectedVersion: version
    )
    try fileManager.copyItem(at: candidateURL, to: stagedURL)
    try validator.validate(
        candidateURL: stagedURL,
        referenceURL: targetURL,
        expectedBundleIdentifier: bundleIdentifier,
        expectedVersion: version
    )
} catch {
    try? fileManager.removeItem(at: stagedURL)
    fail(error.localizedDescription)
}

do {
    try Data().write(to: readyURL, options: .atomic)
} catch {
    try? fileManager.removeItem(at: stagedURL)
    fail("cannot signal readiness: \(error.localizedDescription)")
}

guard waitForExit(of: pid) else {
    try? fileManager.removeItem(at: stagedURL)
    try? fileManager.removeItem(at: readyURL)
    fail("application did not terminate")
}
try? fileManager.removeItem(at: readyURL)

do {
    try fileManager.moveItem(at: targetURL, to: previousURL)
    do {
        try fileManager.moveItem(at: stagedURL, to: targetURL)
    } catch {
        try? fileManager.moveItem(at: previousURL, to: targetURL)
        throw error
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
    try? fileManager.removeItem(at: candidateURL.deletingLastPathComponent())

    if shouldRelaunch {
        let openProcess = Process()
        openProcess.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        openProcess.arguments = [targetURL.path]
        try openProcess.run()
    }
} catch {
    try? fileManager.removeItem(at: stagedURL)
    if shouldRelaunch, fileManager.fileExists(atPath: targetURL.path) {
        let openProcess = Process()
        openProcess.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        openProcess.arguments = [targetURL.path]
        try? openProcess.run()
    }
    fail(error.localizedDescription)
}
