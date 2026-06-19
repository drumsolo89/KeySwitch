import Testing
@testable import KeySwitchCore

@Test func tracksCurrentWord() {
    var buffer = WordBuffer()
    for char in "руддщ" {
        buffer.ingest(char)
    }
    #expect(buffer.snapshot().currentWord == "руддщ")
}

@Test func tracksCompletedWordAfterSpace() {
    var buffer = WordBuffer()
    for char in "руддщ " {
        buffer.ingest(char)
    }
    let snapshot = buffer.snapshot()
    #expect(snapshot.currentWord == "")
    #expect(snapshot.completedWord == "руддщ")
    #expect(snapshot.completedDelimiter == " ")
}

@Test func replacesCurrentWordAfterConversion() {
    var buffer = WordBuffer()
    for char in "руддщ" {
        buffer.ingest(char)
    }
    buffer.replaceCurrentWord(with: "hello")
    #expect(buffer.snapshot().currentWord == "hello")
}

@Test func removesLastCharacterFromCurrentWord() {
    var buffer = WordBuffer()
    for char in "helloo" {
        buffer.ingest(char)
    }
    buffer.deleteBackward()
    #expect(buffer.snapshot().currentWord == "hello")
}

@Test func tracksCompletedWordForConversionAfterSpace() {
    var buffer = WordBuffer()
    for char in "hello " {
        buffer.ingest(char)
    }
    buffer.replaceCompletedWord(with: "руддщ ")
    let snapshot = buffer.snapshot()
    #expect(snapshot.currentWord == "")
    #expect(snapshot.completedWord == "руддщ")
    #expect(snapshot.completedDelimiter == " ")
}

@Test func tracksMappedPunctuationKeysInsideCurrentWord() {
    var buffer = WordBuffer()
    for char in "ghjljk;fq" {
        buffer.ingest(char)
    }
    #expect(buffer.snapshot().currentWord == "ghjljk;fq")
}

@Test func tracksMappedPunctuationAtWordEndUntilWhitespace() {
    var buffer = WordBuffer()
    for char in "ghbdtn, " {
        buffer.ingest(char)
    }
    #expect(buffer.snapshot().completedWord == "ghbdtn,")
    #expect(buffer.snapshot().completedDelimiter == " ")
}
