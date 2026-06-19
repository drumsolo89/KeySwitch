import Foundation
import Testing
import KeySwitchCore
@testable import KeySwitchApp

@Test func settingsArchiveExcludesSensitiveSnippets() throws {
    let service = SettingsArchiveService()
    var archive = service.makeArchive(
        hotkeySettings: HotkeyRoutingSettings(),
        snippets: [
            Snippet(id: "plain", title: "Plain", body: "text"),
            Snippet(id: "secret", title: "Secret", body: "password", sensitive: true)
        ],
        snippetGroups: [],
        rules: [],
        appProfiles: []
    )
    archive.exportedAt = Date(timeIntervalSince1970: 1_700_000_000)

    #expect(archive.snippets.map(\.id) == ["plain"])
    let data = try JSONEncoder().encode(archive)
    #expect(!String(decoding: data, as: UTF8.self).contains("password"))
}

@Test func settingsArchiveRoundTrip() throws {
    let service = SettingsArchiveService()
    var archive = service.makeArchive(
        hotkeySettings: HotkeyRoutingSettings(
            triggerModifier: .capsLock,
            upperCaseHotkey: HotkeyDescriptor(
                key: "u",
                modifiers: ["control", "shift"]
            )
        ),
        snippets: [
            Snippet(
                id: "snippet",
                title: "Signature",
                groupId: "group",
                body: "Regards"
            )
        ],
        snippetGroups: [
            SnippetGroup(id: "group", title: "Signatures")
        ],
        rules: [],
        appProfiles: []
    )
    archive.exportedAt = Date(timeIntervalSince1970: 1_700_000_000)
    let url = FileManager.default.temporaryDirectory
        .appendingPathComponent("keyswitch-settings-\(UUID().uuidString).json")
    defer { try? FileManager.default.removeItem(at: url) }

    try service.write(archive, to: url)
    #expect(try service.read(from: url) == archive)
}

@Test func settingsArchiveRejectsUnsupportedSchema() throws {
    let service = SettingsArchiveService()
    let archive = SettingsArchive(
        schemaVersion: 999,
        hotkeySettings: HotkeyRoutingSettings(),
        snippets: [],
        snippetGroups: [],
        rules: [],
        appProfiles: []
    )
    let url = FileManager.default.temporaryDirectory
        .appendingPathComponent("keyswitch-settings-\(UUID().uuidString).json")
    defer { try? FileManager.default.removeItem(at: url) }
    let encoder = JSONEncoder()
    encoder.dateEncodingStrategy = .iso8601
    try encoder.encode(archive).write(to: url)

    #expect(throws: SettingsArchiveError.self) {
        _ = try service.read(from: url)
    }
}
