import Testing
@testable import KeySwitchCore

@Test func plansCurrentWordReplacement() throws {
    let planner = LastWordConversionPlanner()
    let plan = try planner.planLastWord(from: WordBufferSnapshot(currentWord: "руддщ"))

    #expect(plan.kind == .replaceLastWord)
    #expect(plan.deleteCharacterCount == 5)
    #expect(plan.insertText == "hello")
    #expect(plan.targetLayout == .en)
    #expect(plan.undoRecord.restoreText == "руддщ")
}

@Test func plansCompletedWordReplacementWithDelimiter() throws {
    let planner = LastWordConversionPlanner()
    let plan = try planner.planCompletedWord(
        from: WordBufferSnapshot(currentWord: "", completedWord: "руддщ", completedDelimiter: " ")
    )

    #expect(plan.kind == .replaceCompletedWord)
    #expect(plan.deleteCharacterCount == 6)
    #expect(plan.insertText == "hello ")
    #expect(plan.undoRecord.restoreText == "руддщ ")
    #expect(plan.targetLayout == .en)
}

@Test func plansEnglishWordAndRussianTargetLayout() throws {
    let plan = try LastWordConversionPlanner().planLastWord(
        from: WordBufferSnapshot(currentWord: "hello")
    )
    #expect(plan.insertText == "руддщ")
    #expect(plan.targetLayout == .ru)
}

@Test func plansMixedSuffixWithoutReplacingCorrectPrefix() throws {
    let plan = try LastWordConversionPlanner().planLastWord(
        from: WordBufferSnapshot(currentWord: "helдщ")
    )
    #expect(plan.insertText == "hello")
    #expect(plan.deleteCharacterCount == 5)
    #expect(plan.targetLayout == .en)
}

@Test func failsPlanningEmptyCurrentWord() {
    let planner = LastWordConversionPlanner()
    #expect(throws: LayoutPlanningError.emptyCurrentWord) {
        _ = try planner.planLastWord(from: WordBufferSnapshot())
    }
}

@Test func plansWholeWordWithEmbeddedMappedPunctuation() throws {
    let plan = try LastWordConversionPlanner().planLastWord(
        from: WordBufferSnapshot(currentWord: "ghjljk;fq")
    )
    #expect(plan.deleteCharacterCount == 9)
    #expect(plan.insertText == "продолжай")
    #expect(plan.targetLayout == .ru)
}

@Test func plansSelectedEnglishPhraseWordByWord() throws {
    let plan = try LastWordConversionPlanner().planText(
        "hello world",
        kind: .replaceSelection
    )

    #expect(plan.insertText == "руддщ цщкдв")
    #expect(plan.targetLayout == .ru)
}

@Test func plansMixedLanguageSelectionWithoutForcingOneLayout() throws {
    let plan = try LastWordConversionPlanner().planText(
        "ghbdtn цщкдв!",
        kind: .replaceSelection
    )

    #expect(plan.insertText == "привет world!")
    #expect(plan.targetLayout == nil)
}

@Test func nonSelectionTextKeepsWholeWordMixedCharacterBehavior() throws {
    let plan = try LastWordConversionPlanner().planText(
        "helдщ",
        kind: .replaceLastWord
    )

    #expect(plan.insertText == "hello")
    #expect(plan.targetLayout == .en)
}
