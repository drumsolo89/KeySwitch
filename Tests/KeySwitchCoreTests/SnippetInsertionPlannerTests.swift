import Testing
@testable import KeySwitchCore

@Test func everySnippetModeUsesLayoutIndependentPaste() {
    let planner = SnippetInsertionPlanner()

    for mode in SnippetInsertionMode.allCases {
        #expect(planner.strategy(for: mode) == .layoutIndependentPaste)
    }
}
