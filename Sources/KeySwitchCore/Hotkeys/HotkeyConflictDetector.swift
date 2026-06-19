public struct HotkeyConflict: Equatable, Sendable {
    public var firstOwnerId: String
    public var secondOwnerId: String
    public var descriptor: HotkeyDescriptor

    public init(
        firstOwnerId: String,
        secondOwnerId: String,
        descriptor: HotkeyDescriptor
    ) {
        self.firstOwnerId = firstOwnerId
        self.secondOwnerId = secondOwnerId
        self.descriptor = descriptor
    }
}

public struct HotkeyConflictDetector: Sendable {
    public init() {}

    public func conflicts(
        in descriptors: [(ownerId: String, descriptor: HotkeyDescriptor)]
    ) -> [HotkeyConflict] {
        var ownersBySignature: [String: (String, HotkeyDescriptor)] = [:]
        var result: [HotkeyConflict] = []

        for item in descriptors {
            let signature = Self.signature(item.descriptor)
            if let existing = ownersBySignature[signature] {
                result.append(
                    HotkeyConflict(
                        firstOwnerId: existing.0,
                        secondOwnerId: item.ownerId,
                        descriptor: item.descriptor
                    )
                )
            } else {
                ownersBySignature[signature] = (item.ownerId, item.descriptor)
            }
        }
        return result
    }

    public static func signature(_ descriptor: HotkeyDescriptor) -> String {
        let key = descriptor.key.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let modifiers = descriptor.modifiers.map { $0.lowercased() }.sorted()
        return "\(modifiers.joined(separator: "+"))+\(key)"
    }
}
