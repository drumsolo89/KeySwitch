import Testing
@testable import KeySwitchCore

@Test func resolvesCurrentWordAtCursor() {
    let target = TextContextResolver().resolve(
        text: "start руддщ",
        selection: TextRange(location: 11, length: 0)
    )
    #expect(target?.kind == .replaceLastWord)
    #expect(target?.range == TextRange(location: 6, length: 5))
    #expect(target?.text == "руддщ")
}

@Test func resolvesCompletedWordAndTrailingSpace() {
    let target = TextContextResolver().resolve(
        text: "руддщ ",
        selection: TextRange(location: 6, length: 0)
    )
    #expect(target?.kind == .replaceCompletedWord)
    #expect(target?.range == TextRange(location: 0, length: 6))
    #expect(target?.text == "руддщ ")
}

@Test func resolvesCompletedWordAndMultipleTrailingSpaces() {
    let target = TextContextResolver().resolve(
        text: "start hello  ",
        selection: TextRange(location: 13, length: 0)
    )
    #expect(target?.kind == .replaceCompletedWord)
    #expect(target?.range == TextRange(location: 6, length: 7))
    #expect(target?.text == "hello  ")
}

@Test func resolvesSelectedMultipleWords() {
    let target = TextContextResolver().resolve(
        text: "before руддщ цщкдв after",
        selection: TextRange(location: 7, length: 11)
    )
    #expect(target?.kind == .replaceSelection)
    #expect(target?.text == "руддщ цщкдв")
}

@Test func returnsNilAtStartOfField() {
    let target = TextContextResolver().resolve(
        text: "hello",
        selection: TextRange(location: 0, length: 0)
    )
    #expect(target == nil)
}

@Test func resolvesMistypedWordWithEmbeddedRussianLetterKeys() {
    let target = TextContextResolver().resolve(
        text: "start ghjljk;fq",
        selection: TextRange(location: 15, length: 0)
    )
    #expect(target?.kind == .replaceLastWord)
    #expect(target?.range == TextRange(location: 6, length: 9))
    #expect(target?.text == "ghjljk;fq")
}

@Test func keepsTrailingPunctuationWithCompletedWord() {
    let target = TextContextResolver().resolve(
        text: "ghbdtn, ",
        selection: TextRange(location: 8, length: 0)
    )
    #expect(target?.kind == .replaceCompletedWord)
    #expect(target?.text == "ghbdtn, ")
}
