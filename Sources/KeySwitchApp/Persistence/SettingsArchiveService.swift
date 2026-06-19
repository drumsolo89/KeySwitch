import Foundation
import KeySwitchCore

struct SettingsArchive: Codable, Equatable {
    static let currentSchemaVersion = 1

    var schemaVersion: Int
    var exportedAt: Date
    var hotkeySettings: HotkeyRoutingSettings
    var snippets: [Snippet]
    var snippetGroups: [SnippetGroup]
    var rules: [Rule]
    var appProfiles: [AppProfile]

    init(
        schemaVersion: Int = Self.currentSchemaVersion,
        exportedAt: Date = Date(),
        hotkeySettings: HotkeyRoutingSettings,
        snippets: [Snippet],
        snippetGroups: [SnippetGroup],
        rules: [Rule],
        appProfiles: [AppProfile]
    ) {
        self.schemaVersion = schemaVersion
        self.exportedAt = exportedAt
        self.hotkeySettings = hotkeySettings
        self.snippets = snippets
        self.snippetGroups = snippetGroups
        self.rules = rules
        self.appProfiles = appProfiles
    }

    var safeForImport: SettingsArchive {
        var copy = self
        copy.snippets = snippets.filter { !$0.sensitive }
        return copy
    }
}

enum SettingsArchiveError: LocalizedError {
    case unsupportedSchema(Int)
    case invalidArchive

    var errorDescription: String? {
        switch self {
        case .unsupportedSchema(let version):
            "Версия архива \(version) не поддерживается."
        case .invalidArchive:
            "Файл не является корректным архивом KeySwitch."
        }
    }
}

struct SettingsArchiveService {
    func makeArchive(
        hotkeySettings: HotkeyRoutingSettings,
        snippets: [Snippet],
        snippetGroups: [SnippetGroup],
        rules: [Rule],
        appProfiles: [AppProfile]
    ) -> SettingsArchive {
        SettingsArchive(
            hotkeySettings: hotkeySettings,
            snippets: snippets.filter { !$0.sensitive },
            snippetGroups: snippetGroups,
            rules: rules,
            appProfiles: appProfiles
        )
    }

    func write(_ archive: SettingsArchive, to url: URL) throws {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        try encoder.encode(archive.safeForImport).write(to: url, options: .atomic)
    }

    func read(from url: URL) throws -> SettingsArchive {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let archive = try? decoder.decode(
            SettingsArchive.self,
            from: Data(contentsOf: url)
        ) else {
            throw SettingsArchiveError.invalidArchive
        }
        guard archive.schemaVersion == SettingsArchive.currentSchemaVersion else {
            throw SettingsArchiveError.unsupportedSchema(archive.schemaVersion)
        }
        return archive.safeForImport
    }
}
