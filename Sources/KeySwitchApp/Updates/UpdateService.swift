import AppKit
import Foundation
import KeySwitchCore

enum UpdateCheckState: Equatable {
    case idle
    case checking
    case upToDate
    case available(version: String, url: URL)
    case failed(String)
}

@MainActor
final class UpdateService: ObservableObject {
    @Published private(set) var state: UpdateCheckState = .idle

    let releasesURL = URL(string: "https://github.com/drumsolo89/KeySwitch/releases")!
    private let latestReleaseURL = URL(
        string: "https://api.github.com/repos/drumsolo89/KeySwitch/releases/latest"
    )!

    var currentVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
            ?? "development"
    }

    func check() {
        guard state != .checking else {
            return
        }

        state = .checking
        Task {
            do {
                var request = URLRequest(url: latestReleaseURL)
                request.setValue("KeySwitch/(currentVersion)", forHTTPHeaderField: "User-Agent")
                request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
                let (data, response) = try await URLSession.shared.data(for: request)
                guard let response = response as? HTTPURLResponse else {
                    throw UpdateCheckError.invalidResponse
                }
                if response.statusCode == 404 {
                    state = .failed("На GitHub пока нет опубликованных релизов.")
                    return
                }
                guard (200..<300).contains(response.statusCode) else {
                    throw UpdateCheckError.httpStatus(response.statusCode)
                }

                let release = try JSONDecoder().decode(GitHubRelease.self, from: data)
                guard let current = UpdateVersion(currentVersion),
                      let latest = UpdateVersion(release.tagName) else {
                    throw UpdateCheckError.invalidVersion
                }
                state = latest > current
                    ? .available(version: release.tagName, url: release.htmlURL)
                    : .upToDate
            } catch {
                state = .failed("Не удалось проверить обновления: (error.localizedDescription)")
            }
        }
    }

    func openReleases() {
        NSWorkspace.shared.open(releasesURL)
    }

    func openRelease(_ url: URL) {
        NSWorkspace.shared.open(url)
    }
}

private struct GitHubRelease: Decodable {
    let tagName: String
    let htmlURL: URL

    enum CodingKeys: String, CodingKey {
        case tagName = "tag_name"
        case htmlURL = "html_url"
    }
}

private enum UpdateCheckError: LocalizedError {
    case invalidResponse
    case httpStatus(Int)
    case invalidVersion

    var errorDescription: String? {
        switch self {
        case .invalidResponse:
            "GitHub вернул некорректный ответ."
        case .httpStatus(let status):
            "GitHub вернул HTTP \(status)."
        case .invalidVersion:
            "Не удалось сравнить версии приложения."
        }
    }
}
