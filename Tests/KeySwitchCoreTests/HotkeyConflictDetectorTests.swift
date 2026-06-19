import Testing
@testable import KeySwitchCore

@Test func detectsEquivalentHotkeysRegardlessOfModifierOrderAndCase() {
    let detector = HotkeyConflictDetector()
    let conflicts = detector.conflicts(
        in: [
            (
                "one",
                HotkeyDescriptor(
                    key: "U",
                    modifiers: ["option", "control"]
                )
            ),
            (
                "two",
                HotkeyDescriptor(
                    key: "u",
                    modifiers: ["Control", "Option"]
                )
            )
        ]
    )

    #expect(conflicts.count == 1)
    #expect(conflicts.first?.firstOwnerId == "one")
    #expect(conflicts.first?.secondOwnerId == "two")
}

@Test func allowsDifferentHotkeys() {
    let conflicts = HotkeyConflictDetector().conflicts(
        in: [
            ("one", HotkeyDescriptor(key: "-", modifiers: ["control"])),
            ("two", HotkeyDescriptor(key: "u", modifiers: ["control"]))
        ]
    )
    #expect(conflicts.isEmpty)
}
