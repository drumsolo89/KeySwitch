import Testing
@testable import KeySwitchCore

@Test func convertsRussianMistypedHelloToEnglish() {
    let converter = LayoutConverter()
    #expect(converter.convert("руддщ", from: .ru, to: .en) == "hello")
}

@Test func togglesRussianTextToEnglish() {
    let converter = LayoutConverter()
    #expect(converter.toggleRuEn("руддщ") == "hello")
}

@Test func convertsEnglishToRussian() {
    let converter = LayoutConverter()
    #expect(converter.convert("ghbdtn", from: .en, to: .ru) == "привет")
}

@Test func convertsRussianLetterKeysInsideEnglishMistypedWord() {
    let converter = LayoutConverter()
    #expect(converter.toggleRuEn("ghjljk;bv") == "продолжим")
    #expect(converter.toggleRuEn("gjghj,eq") == "попробуй")
    #expect(converter.toggleRuEn("ghjljk;fq") == "продолжай")
}

@Test func preservesLowercaseForUnshiftedPunctuationKeys() {
    let result = LayoutConverter().toggleRuEnWithTarget("ghjljk;fq")
    #expect(result.text == "продолжай")
    #expect(result.targetLayout == .ru)
}

@Test func mapsShiftedPunctuationKeysToUppercaseRussianLetters() {
    let converter = LayoutConverter()
    #expect(converter.toggleRuEn("ghjljk:Fq") == "продолЖАй")
    #expect(converter.toggleRuEn("ntcn<") == "тест<")
}

@Test func preservesTrailingSentencePunctuation() {
    let converter = LayoutConverter()
    #expect(converter.toggleRuEn("ghbdtn,") == "привет,")
    #expect(converter.toggleRuEn("ghbdtn;") == "привет;")
    #expect(converter.toggleRuEn("ghbdtn.") == "привет.")
}

@Test func togglesEnglishHelloToRussianKeys() {
    let result = LayoutConverter().toggleRuEnWithTarget("hello")
    #expect(result.text == "руддщ")
    #expect(result.targetLayout == .ru)
}

@Test func mixedWordUsesFirstScriptAsTargetEnglish() {
    let result = LayoutConverter().toggleRuEnWithTarget("helдщ")
    #expect(result.text == "hello")
    #expect(result.targetLayout == .en)
}

@Test func mixedWordUsesFirstScriptAsTargetRussian() {
    let result = LayoutConverter().toggleRuEnWithTarget("рудlo")
    #expect(result.text == "руддщ")
    #expect(result.targetLayout == .ru)
}

@Test func mixedWordPreservesCaseAndPunctuation() {
    let result = LayoutConverter().toggleRuEnWithTarget("Helдщ!")
    #expect(result.text == "Hello!")
    #expect(result.targetLayout == .en)
}

@Test func preservesEveryUppercaseLetterWhenConvertingLatinSnippetText() {
    let result = LayoutConverter().toggleRuEnWithTarget("DemoCase070589")
    #expect(result.text == "ВуьщСфыу070589")
    #expect(result.targetLayout == .ru)
}

@Test func selectionConvertsMultipleWordsAndPreservesWhitespace() {
    let result = LayoutConverter().toggleSelection("руддщ  \nцщкдв")

    #expect(result.text == "hello  \nworld")
    #expect(result.targetLayout == .en)
}

@Test func selectionTogglesEveryEnglishWordToRussian() {
    let result = LayoutConverter().toggleSelection("hello world")

    #expect(result.text == "руддщ цщкдв")
    #expect(result.targetLayout == .ru)
}

@Test func selectionTogglesMixedLanguageWordsIndependently() {
    let result = LayoutConverter().toggleSelection("ghbdtn цщкдв!")

    #expect(result.text == "привет world!")
    #expect(result.targetLayout == nil)
}

@Test func selectionNormalizesMixedCharactersInsideOneWord() {
    let result = LayoutConverter().toggleSelection("helдщ")

    #expect(result.text == "hello")
    #expect(result.targetLayout == .en)
}

@Test func convertsRequestedMultiWordSelectionExample() {
    let result = LayoutConverter().toggleSelection("ghdtn 'nj yfdfkmysq")
    #expect(result.text == "првет это навальный")
    #expect(result.targetLayout == .ru)
}

@Test func preservesPairedQuotesAroundConvertedText() {
    let result = LayoutConverter().toggleRuEnWithTarget("'ghbdtn'")
    #expect(result.text == "'привет'")
    #expect(result.targetLayout == .ru)
}

@Test func selectionTogglesEveryTokenInComplexMixedSentence() {
    let source = "привет ljhjujq lheu как втои дела?"
    let result = LayoutConverter().toggleSelection(source)

    #expect(result.text == "ghbdtn дорогой друг rfr dnjb ltkf?")
    #expect(result.targetLayout == nil)
}
