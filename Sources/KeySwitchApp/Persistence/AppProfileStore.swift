import Foundation
import KeySwitchCore

struct AppProfileStore {
    private let userDefaults: UserDefaults
    private let key = "keyswitch.appProfiles.v1"

    init(userDefaults: UserDefaults = .standard) {
        self.userDefaults = userDefaults
    }

    func load() -> [AppProfile] {
        guard let data = userDefaults.data(forKey: key),
              let profiles = try? JSONDecoder().decode([AppProfile].self, from: data) else {
            return []
        }
        return profiles
    }

    func save(_ profiles: [AppProfile]) {
        guard let data = try? JSONEncoder().encode(profiles) else {
            return
        }
        userDefaults.set(data, forKey: key)
    }
}
