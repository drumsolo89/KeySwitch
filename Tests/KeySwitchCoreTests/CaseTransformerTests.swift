import Testing
@testable import KeySwitchCore

@Test func togglesCaseCharacterByCharacter() {
    let result = CaseTransformer().transform("Hello МИР 42!", using: .toggle)
    #expect(result == "hELLO мир 42!")
}

@Test func convertsSelectionToUpperCase() {
    let result = CaseTransformer().transform("Hello мир", using: .upper)
    #expect(result == "HELLO МИР")
}

@Test func convertsSelectionToLowerCase() {
    let result = CaseTransformer().transform("Hello МИР", using: .lower)
    #expect(result == "hello мир")
}
