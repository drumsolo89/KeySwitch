public struct UpdateArchiveSelector: Sendable {
    public init() {}

    public func archiveName(for releaseTag: String, availableNames: [String]) -> String? {
        let version = releaseTag.hasPrefix("v")
            ? String(releaseTag.dropFirst())
            : releaseTag
        let preferred = "KeySwitch-\(version).zip"
        if let exact = availableNames.first(where: {
            $0.caseInsensitiveCompare(preferred) == .orderedSame
        }) {
            return exact
        }
        return availableNames.first(where: {
            $0.hasPrefix("KeySwitch-")
                && $0.lowercased().hasSuffix(".zip")
                && !$0.lowercased().contains("source")
        })
    }
}
