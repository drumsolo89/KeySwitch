import Testing
@testable import KeySwitchCore

@Test func detectsControlTap() {
    var detector = ModifierTapDetector(target: .control, maxTapMilliseconds: 220)
    #expect(detector.ingest(HotkeyInputEvent(phase: .modifierDown, modifier: .control, timestampMilliseconds: 1000)) == nil)
    let detection = detector.ingest(HotkeyInputEvent(phase: .modifierUp, modifier: .control, timestampMilliseconds: 1120))
    #expect(detection == HotkeyDetection(modifier: .control, durationMilliseconds: 120))
}

@Test func ignoresLongControlHold() {
    var detector = ModifierTapDetector(target: .control, maxTapMilliseconds: 220)
    _ = detector.ingest(HotkeyInputEvent(phase: .modifierDown, modifier: .control, timestampMilliseconds: 1000))
    let detection = detector.ingest(HotkeyInputEvent(phase: .modifierUp, modifier: .control, timestampMilliseconds: 1500))
    #expect(detection == nil)
}

@Test func cancelsTapWhenRegularKeyIsPressed() {
    var detector = ModifierTapDetector(target: .control, maxTapMilliseconds: 220)
    _ = detector.ingest(HotkeyInputEvent(phase: .modifierDown, modifier: .control, timestampMilliseconds: 1000))
    _ = detector.ingest(HotkeyInputEvent(phase: .keyDown, timestampMilliseconds: 1040))
    let detection = detector.ingest(HotkeyInputEvent(phase: .modifierUp, modifier: .control, timestampMilliseconds: 1100))
    #expect(detection == nil)
}

@Test func detectsEverySupportedModifierAsConfigured() {
    for modifier in ModifierKey.allCases {
        var detector = ModifierTapDetector(target: modifier, maxTapMilliseconds: 220)
        _ = detector.ingest(
            HotkeyInputEvent(
                phase: .modifierDown,
                modifier: modifier,
                timestampMilliseconds: 1000
            )
        )
        let detection = detector.ingest(
            HotkeyInputEvent(
                phase: .modifierUp,
                modifier: modifier,
                timestampMilliseconds: 1100
            )
        )
        #expect(detection?.modifier == modifier)
    }
}
