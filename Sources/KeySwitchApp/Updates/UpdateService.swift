import AppKit
import Foundation
import KeySwitchCore

struct AvailableUpdate: Equatable, Sendable {
    let version: String
    let pageURL: URL
    let archiveURL: URL
}

enum UpdateCheckState: Equatable {
    case idle
    case checking
    case upToDate
    case available(AvailableUpdate)
    case downloading(version: String)
    case preparing(version: String)
    case installing(version: String)
    case failed(String)
}

@MainActor
final class UpdateService: ObservableObject {
    @Published private(set) var state: UpdateCheckState = .idle
    @Published var automaticallyChecksForUpdates: Bool {
        didSet {
            userDefaults.set(automaticallyChecksForUpdates, forKey: Self.autoCheckKey)
            reconcileTimer()
        }
    }
    @Published var automaticallyInstallsUpdates: Bool {
        didSet {
            userDefaults.set(automaticallyInstallsUpdates, forKey: Self.autoInstallKey)
        }
    }

    let releasesURL = URL(string: "https://github.com/drumsolo89/KeySwitch/releases")!
    private let latestReleaseURL = URL(
        string: "https://api.github.com/repos/drumsolo89/KeySwitch/releases/latest"
    )!
    private let userDefaults: UserDefaults
    private let installer = UpdateInstaller()
    private var timer: Timer?
    private static let autoCheckKey = "keyswitch.updates.autoCheck"
    private static let autoInstallKey = "keyswitch.updates.autoInstall"

    init(userDefaults: UserDefaults = .standard) {
        self.userDefaults = userDefaults
        self.automaticallyChecksForUpdates = userDefaults.object(forKey: Self.autoCheckKey)
            .map { _ in userDefaults.bool(forKey: Self.autoCheckKey) } ?? true
        self.automaticallyInstallsUpdates = userDefaults.object(forKey: Self.autoInstallKey)
            .map { _ in userDefaults.bool(forKey: Self.autoInstallKey) } ?? true
    }

    var currentVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
            ?? "development"
    }

    func startAutomaticChecks() {
        reconcileTimer()
        guard automaticallyChecksForUpdates else {
            return
        }
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(3))
            self?.check()
        }
    }

    func check() {
        guard state != .checking else {
            return
        }
        state = .checking
        Task {
            do {
                let release = try await fetchLatestRelease()
                guard let current = UpdateVersion(currentVersion),
                      let latest = UpdateVersion(release.tagName) else {
                    throw UpdateCheckError.invalidVersion
                }
                guard latest > current else {
                    state = .upToDate
                    return
                }
                let selector = UpdateArchiveSelector()
                guard let assetName = selector.archiveName(
                    for: release.tagName,
                    availableNames: release.assets.map(\.name)
                ),
                let asset = release.assets.first(where: { $0.name == assetName }) else {
                    throw UpdateCheckError.archiveMissing
                }
                let update = AvailableUpdate(
                    version: latest.stringValue,
                    pageURL: release.htmlURL,
                    archiveURL: asset.downloadURL
                )
                state = .available(update)
                if automaticallyInstallsUpdates {
                    install(update)
                }
            } catch {
                state = .failed("Не удалось проверить обновления: \(error.localizedDescription)")
            }
        }
    }

    func installAvailableUpdate() {
        guard case .available(let update) = state else {
            return
        }
        install(update)
    }

    func openReleases() {
        NSWorkspace.shared.open(releasesURL)
    }

    func openRelease(_ url: URL) {
        NSWorkspace.shared.open(url)
    }

    private func install(_ update: AvailableUpdate) {
        state = .downloading(version: update.version)
        Task {
            do {
                let (archiveURL, response) = try await URLSession.shared.download(from: update.archiveURL)
                guard let response = response as? HTTPURLResponse,
                      (200..<300).contains(response.statusCode) else {
                    throw UpdateCheckError.invalidResponse
                }
                state = .preparing(version: update.version)
                let currentBundleURL = Bundle.main.bundleURL
                let installer = self.installer
                let prepared = try await Task.detached {
                    try installer.prepare(
                        archiveURL: archiveURL,
                        version: update.version,
                        currentBundleURL: currentBundleURL
                    )
                }.value
                state = .installing(version: update.version)
                try await installer.launch(prepared)
            } catch {
                state = .failed("Не удалось установить обновление: \(error.localizedDescription)")
            }
        }
    }

    private func fetchLatestRelease() async throws -> GitHubRelease {
        var request = URLRequest(url: latestReleaseURL)
        request.setValue("KeySwitch/\(currentVersion)", forHTTPHeaderField: "User-Agent")
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let response = response as? HTTPURLResponse else {
            throw UpdateCheckError.invalidResponse
        }
        if response.statusCode == 404 {
            throw UpdateCheckError.noPublishedReleases
        }
        guard (200..<300).contains(response.statusCode) else {
            throw UpdateCheckError.httpStatus(response.statusCode)
        }
        return try JSONDecoder().decode(GitHubRelease.self, from: data)
    }

    private func reconcileTimer() {
        timer?.invalidate()
        timer = nil
        guard automaticallyChecksForUpdates else {
            return
        }
        timer = Timer.scheduledTimer(withTimeInterval: 6 * 60 * 60, repeats: true) {
            [weak self] _ in
            Task { @MainActor in
                self?.check()
            }
        }
    }
}

private struct GitHubRelease: Decodable {
    let tagName: String
    let htmlURL: URL
    let assets: [GitHubReleaseAsset]

    enum CodingKeys: String, CodingKey {
        case tagName = "tag_name"
        case htmlURL = "html_url"
        case assets
    }
}

private struct GitHubReleaseAsset: Decodable {
    let name: String
    let downloadURL: URL

    enum CodingKeys: String, CodingKey {
        case name
        case downloadURL = "browser_download_url"
    }
}

private enum UpdateCheckError: LocalizedError {
    case invalidResponse
    case httpStatus(Int)
    case invalidVersion
    case archiveMissing
    case noPublishedReleases

    var errorDescription: String? {
        switch self {
        case .invalidResponse:
            "GitHub вернул некорректный ответ."
        case .httpStatus(let status):
            "GitHub вернул HTTP \(status)."
        case .invalidVersion:
            "Не удалось сравнить версии приложения."
        case .archiveMissing:
            "Релиз не содержит установочный ZIP KeySwitch."
        case .noPublishedReleases:
            "На GitHub пока нет опубликованных релизов."
        }
    }
}
