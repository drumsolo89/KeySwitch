public enum CaseTransformation: String, Codable, Sendable, CaseIterable, Identifiable {
    case toggle
    case upper
    case lower

    public var id: Self { self }
}

public struct CaseTransformer: Sendable {
    public init() {}

    public func transform(
        _ text: String,
        using transformation: CaseTransformation
    ) -> String {
        switch transformation {
        case .upper:
            text.uppercased()
        case .lower:
            text.lowercased()
        case .toggle:
            String(
                text.map { character in
                    let value = String(character)
                    if value == value.uppercased(), value != value.lowercased() {
                        return Character(value.lowercased())
                    }
                    if value == value.lowercased(), value != value.uppercased() {
                        return Character(value.uppercased())
                    }
                    return character
                }
            )
        }
    }
}
