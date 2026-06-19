import Foundation
import KeySwitchCore

struct SnippetGroupStore {
    private let userDefaults: UserDefaults
    private let key = "keyswitch.snippetGroups.v1"

    init(userDefaults: UserDefaults = .standard) {
        self.userDefaults = userDefaults
    }

    func load() -> [SnippetGroup] {
        guard let data = userDefaults.data(forKey: key) else {
            return []
        }
        return (try? JSONDecoder().decode([SnippetGroup].self, from: data)) ?? []
    }

    @discardableResult
    func save(_ groups: [SnippetGroup]) -> Bool {
        guard let data = try? JSONEncoder().encode(groups) else {
            return false
        }
        userDefaults.set(data, forKey: key)
        return true
    }
}
