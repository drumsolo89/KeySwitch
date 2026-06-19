public struct SecureInputPolicy: Sendable {
    public init() {}

    public func isSecure(
        secureEventInputEnabled: Bool,
        role: String?,
        subrole: String?
    ) -> Bool {
        if secureEventInputEnabled {
            return true
        }
        let secureValues = ["AXSecureTextField", "AXSecureTextFieldSubrole"]
        return secureValues.contains(role ?? "")
            || secureValues.contains(subrole ?? "")
    }
}
