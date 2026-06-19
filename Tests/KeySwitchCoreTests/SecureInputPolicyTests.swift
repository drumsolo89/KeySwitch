import Testing
@testable import KeySwitchCore

@Test func secureEventInputAlwaysBlocksTextHandling() {
    #expect(
        SecureInputPolicy().isSecure(
            secureEventInputEnabled: true,
            role: "AXTextField",
            subrole: nil
        )
    )
}

@Test func secureFieldRoleBlocksTextHandling() {
    #expect(
        SecureInputPolicy().isSecure(
            secureEventInputEnabled: false,
            role: "AXSecureTextField",
            subrole: nil
        )
    )
}

@Test func normalTextFieldAllowsTextHandling() {
    #expect(
        !SecureInputPolicy().isSecure(
            secureEventInputEnabled: false,
            role: "AXTextField",
            subrole: nil
        )
    )
}
