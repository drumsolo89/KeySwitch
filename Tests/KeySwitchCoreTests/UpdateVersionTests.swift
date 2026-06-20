import Testing
@testable import KeySwitchCore

@Test func parsesReleaseVersionWithOptionalVPrefix() throws {
    #expect(UpdateVersion("v0.4.0") == UpdateVersion("0.4.0"))
    #expect(UpdateVersion("1.2") == UpdateVersion("1.2.0"))
}

@Test func comparesReleaseVersionsNumerically() throws {
    let current = try #require(UpdateVersion("0.4.9"))
    let patch = try #require(UpdateVersion("0.4.10"))
    let minor = try #require(UpdateVersion("0.5.0"))

    #expect(current < patch)
    #expect(patch < minor)
}

@Test func rejectsMalformedReleaseVersions() {
    #expect(UpdateVersion("release") == nil)
    #expect(UpdateVersion("1") == nil)
    #expect(UpdateVersion("1..2") == nil)
}
