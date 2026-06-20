import Testing
@testable import KeySwitchCore

@Test
func selectsExactVersionedUpdateArchive() {
    let selector = UpdateArchiveSelector()
    let names = ["Source.zip", "KeySwitch-0.5.0.zip", "KeySwitch-0.4.1.zip"]

    #expect(selector.archiveName(for: "v0.5.0", availableNames: names) == "KeySwitch-0.5.0.zip")
}

@Test
func fallsBackToKeySwitchZipButNeverSourceArchive() {
    let selector = UpdateArchiveSelector()
    let names = ["KeySwitch-source.zip", "KeySwitch-universal.zip"]

    #expect(selector.archiveName(for: "v1.0.0", availableNames: names) == "KeySwitch-universal.zip")
}

@Test
func rejectsReleaseWithoutInstallableArchive() {
    let selector = UpdateArchiveSelector()

    #expect(selector.archiveName(for: "v1.0.0", availableNames: ["source.tar.gz"]) == nil)
}
