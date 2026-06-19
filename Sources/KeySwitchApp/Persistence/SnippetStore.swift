import Foundation
import KeySwitchCore
import Security

protocol SecureSnippetBodyStore {
    func body(for snippetId: String) -> String?
    func save(_ body: String, for snippetId: String) -> Bool
    func deleteBody(for snippetId: String)
}

struct KeychainSnippetBodyStore: SecureSnippetBodyStore {
    private let service = "pro.jarvise.keyswitch.snippets"

    func body(for snippetId: String) -> String? {
        let query: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: service,
            kSecAttrAccount: snippetId,
            kSecReturnData: true,
            kSecMatchLimit: kSecMatchLimitOne
        ]
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else {
            return nil
        }
        return String(data: data, encoding: .utf8)
    }

    func save(_ body: String, for snippetId: String) -> Bool {
        let lookup: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: service,
            kSecAttrAccount: snippetId
        ]
        let attributes: [CFString: Any] = [
            kSecValueData: Data(body.utf8),
            kSecAttrAccessible: kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        ]
        let updateStatus = SecItemUpdate(lookup as CFDictionary, attributes as CFDictionary)
        if updateStatus == errSecSuccess {
            return true
        }
        guard updateStatus == errSecItemNotFound else {
            return false
        }

        var item = lookup
        attributes.forEach { item[$0.key] = $0.value }
        return SecItemAdd(item as CFDictionary, nil) == errSecSuccess
    }

    func deleteBody(for snippetId: String) {
        let query: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: service,
            kSecAttrAccount: snippetId
        ]
        SecItemDelete(query as CFDictionary)
    }
}

struct SnippetStore {
    private let userDefaults: UserDefaults
    private let secureBodyStore: SecureSnippetBodyStore
    private let key = "keyswitch.snippets.v1"

    init(
        userDefaults: UserDefaults = .standard,
        secureBodyStore: SecureSnippetBodyStore = KeychainSnippetBodyStore()
    ) {
        self.userDefaults = userDefaults
        self.secureBodyStore = secureBodyStore
    }

    func load() -> [Snippet] {
        guard let data = userDefaults.data(forKey: key),
              var snippets = try? JSONDecoder().decode([Snippet].self, from: data) else {
            return []
        }

        var needsSanitizing = false
        for index in snippets.indices where snippets[index].sensitive {
            if let secureBody = secureBodyStore.body(for: snippets[index].id) {
                snippets[index].body = secureBody
            } else if !snippets[index].body.isEmpty,
                      secureBodyStore.save(snippets[index].body, for: snippets[index].id) {
                needsSanitizing = true
            }
        }
        if needsSanitizing {
            persistMetadata(snippets)
        }
        return snippets
    }

    @discardableResult
    func save(_ snippets: [Snippet]) -> Bool {
        let previous = persistedSnippets()
        for snippet in snippets where snippet.sensitive {
            guard secureBodyStore.save(snippet.body, for: snippet.id) else {
                return false
            }
        }

        guard persistMetadata(snippets) else {
            return false
        }

        let sensitiveIds = Set(snippets.lazy.filter(\.sensitive).map(\.id))
        for snippet in previous where snippet.sensitive && !sensitiveIds.contains(snippet.id) {
            secureBodyStore.deleteBody(for: snippet.id)
        }
        return true
    }

    private func persistedSnippets() -> [Snippet] {
        guard let data = userDefaults.data(forKey: key) else {
            return []
        }
        return (try? JSONDecoder().decode([Snippet].self, from: data)) ?? []
    }

    @discardableResult
    private func persistMetadata(_ snippets: [Snippet]) -> Bool {
        let sanitized = snippets.map { snippet in
            var metadata = snippet
            if metadata.sensitive {
                metadata.body = ""
            }
            return metadata
        }
        guard let data = try? JSONEncoder().encode(sanitized) else {
            return false
        }
        userDefaults.set(data, forKey: key)
        return true
    }
}
