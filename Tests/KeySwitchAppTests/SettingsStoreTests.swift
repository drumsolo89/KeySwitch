import Foundation
import Testing
import KeySwitchCore
@testable import KeySwitchApp

private final class InMemorySecureSnippetBodyStore: SecureSnippetBodyStore {
    var bodies: [String: String] = [:]
    var shouldFailSave = false

    func body(for snippetId: String) -> String? {
        bodies[snippetId]
    }

    func save(_ body: String, for snippetId: String) -> Bool {
        guard !shouldFailSave else { return false }
        bodies[snippetId] = body
        return true
    }

    func deleteBody(for snippetId: String) {
        bodies.removeValue(forKey: snippetId)
    }
}

@Test func snippetStoreRoundTrip() {
    let suiteName = "pro.jarvise.keyswitch.tests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suiteName)!
    defer { defaults.removePersistentDomain(forName: suiteName) }
    let store = SnippetStore(userDefaults: defaults)
    let snippets = [
        Snippet(
            id: "snippet",
            title: "Signature",
            body: "Best regards",
            hotkey: HotkeyDescriptor(key: "-", modifiers: ["control"])
        )
    ]

    store.save(snippets)
    #expect(store.load() == snippets)
}

@Test func snippetGroupStoreRoundTrip() {
    let suiteName = "pro.jarvise.keyswitch.tests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suiteName)!
    defer { defaults.removePersistentDomain(forName: suiteName) }
    let store = SnippetGroupStore(userDefaults: defaults)
    let groups = [
        SnippetGroup(id: "signatures", title: "Signatures"),
        SnippetGroup(id: "disabled", title: "Disabled", enabled: false)
    ]

    #expect(store.save(groups))
    #expect(store.load() == groups)
}

@Test func sensitiveSnippetBodyIsStoredOutsideUserDefaults() throws {
    let suiteName = "pro.jarvise.keyswitch.tests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suiteName)!
    defer { defaults.removePersistentDomain(forName: suiteName) }
    let secureStore = InMemorySecureSnippetBodyStore()
    let store = SnippetStore(userDefaults: defaults, secureBodyStore: secureStore)
    let snippet = Snippet(
        id: "secret",
        title: "Secret",
        body: "not-in-defaults",
        sensitive: true
    )

    #expect(store.save([snippet]))
    let persistedData = try #require(defaults.data(forKey: "keyswitch.snippets.v1"))
    let persisted = try JSONDecoder().decode([Snippet].self, from: persistedData)
    #expect(persisted.first?.body == "")
    #expect(secureStore.bodies["secret"] == "not-in-defaults")
    #expect(store.load() == [snippet])
}

@Test func sensitiveSnippetMigrationSanitizesLegacyBody() throws {
    let suiteName = "pro.jarvise.keyswitch.tests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suiteName)!
    defer { defaults.removePersistentDomain(forName: suiteName) }
    let secureStore = InMemorySecureSnippetBodyStore()
    let snippet = Snippet(
        id: "legacy-secret",
        title: "Legacy Secret",
        body: "legacy-body",
        sensitive: true
    )
    defaults.set(try JSONEncoder().encode([snippet]), forKey: "keyswitch.snippets.v1")
    let store = SnippetStore(userDefaults: defaults, secureBodyStore: secureStore)

    #expect(store.load() == [snippet])
    let persistedData = try #require(defaults.data(forKey: "keyswitch.snippets.v1"))
    let persisted = try JSONDecoder().decode([Snippet].self, from: persistedData)
    #expect(persisted.first?.body == "")
    #expect(secureStore.bodies["legacy-secret"] == "legacy-body")
}

@Test func sensitiveSnippetSecretIsDeletedWhenNoLongerSensitive() {
    let suiteName = "pro.jarvise.keyswitch.tests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suiteName)!
    defer { defaults.removePersistentDomain(forName: suiteName) }
    let secureStore = InMemorySecureSnippetBodyStore()
    let store = SnippetStore(userDefaults: defaults, secureBodyStore: secureStore)
    var snippet = Snippet(
        id: "secret",
        title: "Secret",
        body: "body",
        sensitive: true
    )
    #expect(store.save([snippet]))

    snippet.sensitive = false
    #expect(store.save([snippet]))
    #expect(secureStore.bodies["secret"] == nil)
    #expect(store.load() == [snippet])
}

@Test func failedSecureSaveDoesNotPersistSensitiveBodyMetadata() {
    let suiteName = "pro.jarvise.keyswitch.tests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suiteName)!
    defer { defaults.removePersistentDomain(forName: suiteName) }
    let secureStore = InMemorySecureSnippetBodyStore()
    secureStore.shouldFailSave = true
    let store = SnippetStore(userDefaults: defaults, secureBodyStore: secureStore)
    let snippet = Snippet(
        id: "secret",
        title: "Secret",
        body: "body",
        sensitive: true
    )

    #expect(!store.save([snippet]))
    #expect(defaults.data(forKey: "keyswitch.snippets.v1") == nil)
}

@Test func ruleStoreRoundTrip() {
    let suiteName = "pro.jarvise.keyswitch.tests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suiteName)!
    defer { defaults.removePersistentDomain(forName: suiteName) }
    let store = RuleStore(userDefaults: defaults)
    let rules = [SystemRules.terminalDisablesSnippets]

    store.save(rules)
    #expect(store.load() == rules)
}

@Test func appProfileStoreRoundTrip() {
    let suiteName = "pro.jarvise.keyswitch.tests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suiteName)!
    defer { defaults.removePersistentDomain(forName: suiteName) }
    let store = AppProfileStore(userDefaults: defaults)
    let profiles = [
        AppProfile(
            id: "profile",
            bundleIdentifier: "com.example.app",
            displayName: "Example"
        )
    ]

    store.save(profiles)
    #expect(store.load() == profiles)
}
