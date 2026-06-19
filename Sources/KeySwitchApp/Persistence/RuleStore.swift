import Foundation
import KeySwitchCore

struct RuleStore {
    private let userDefaults: UserDefaults
    private let key = "keyswitch.rules.v1"

    init(userDefaults: UserDefaults = .standard) {
        self.userDefaults = userDefaults
    }

    func load() -> [Rule] {
        guard let data = userDefaults.data(forKey: key),
              let rules = try? JSONDecoder().decode([Rule].self, from: data) else {
            return []
        }
        return rules
    }

    func save(_ rules: [Rule]) {
        guard let data = try? JSONEncoder().encode(rules) else {
            return
        }
        userDefaults.set(data, forKey: key)
    }
}
