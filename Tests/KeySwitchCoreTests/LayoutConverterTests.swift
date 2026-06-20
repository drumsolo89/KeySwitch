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
    let result = LayoutConverter().toggleRuEnWithTarget("DrumSolo070589")
    #expect(result.text == "ВкгьЫщдщ070589")
    #expect(result.targetLayout == .ru)
}

@Test func selectionConvertsMultipleWordsAndPreservesWhitespace() {
    let result = LayoutConverter().toggleRuEnWithTarget("руддщ цщкдв")
    #expect(result.text == "hello world")
    #expect(result.targetLayout == .en)
}

@Test func convertsRequestedMultiWordSelectionExample() {
    let result = LayoutConverter().toggleRuEnWithTarget("ghdtn 'nj yfdfkmysq")
    #expect(result.text == "првет это навальный")
    #expect(result.targetLayout == .ru)
}

@Test func preservesPairedQuotesAroundConvertedText() {
    let result = LayoutConverter().toggleRuEnWithTarget("'ghbdtn'")
    #expect(result.text == "'привет'")
    #expect(result.targetLayout == .ru)
}

@Test func convertsComplexMixedSentenceWithoutChangingCorrectRussianText() {
    let source = "привет ljhjujq lheu как втои дела?"
    let result = LayoutConverter().toggleRuEnWithTarget(source)

    #expect(result.text == "привет дорогой друг как втои дела?")
    #expect(result.targetLayout == .ru)
}
