public struct LayoutConversionResult: Equatable, Sendable {
    public var text: String
    public var targetLayout: KeyboardLayout?

    public init(text: String, targetLayout: KeyboardLayout?) {
        self.text = text
        self.targetLayout = targetLayout
    }
}

public struct LayoutConverter: Sendable {
    private let ruToEn: [Character: Character]
    private let enToRu: [Character: Character]

    public init() {
        let letterPairs: [(Character, Character)] = [
            ("й", "q"), ("ц", "w"), ("у", "e"), ("к", "r"), ("е", "t"), ("н", "y"),
            ("г", "u"), ("ш", "i"), ("щ", "o"), ("з", "p"), ("х", "["), ("ъ", "]"),
            ("ф", "a"), ("ы", "s"), ("в", "d"), ("а", "f"), ("п", "g"), ("р", "h"),
            ("о", "j"), ("л", "k"), ("д", "l"),
            ("я", "z"), ("ч", "x"), ("с", "c"), ("м", "v"), ("и", "b"), ("т", "n"),
            ("ь", "m")
        ]
        let symbolPairs: [(Character, Character)] = [
            ("ж", ";"), ("Ж", ":"),
            ("э", "'"), ("Э", "\""),
            ("б", ","), ("Б", "<"),
            ("ю", "."), ("Ю", ">"),
            (".", "/"), (",", "?")
        ]

        var forward: [Character: Character] = [:]
        var backward: [Character: Character] = [:]

        for (ru, en) in letterPairs {
            forward[ru] = en
            backward[en] = ru

            let ruUpper = Character(String(ru).uppercased())
            let enUpper = Character(String(en).uppercased())
            forward[ruUpper] = enUpper
            backward[enUpper] = ruUpper
        }
        for (ru, en) in symbolPairs {
            forward[ru] = en
            backward[en] = ru
        }

        self.ruToEn = forward
        self.enToRu = backward
    }

    public func convert(_ text: String, from source: KeyboardLayout, to target: KeyboardLayout) -> String {
        guard source != target else {
            return text
        }

        let table: [Character: Character]
        switch (source, target) {
        case (.ru, .en):
            table = ruToEn
        case (.en, .ru):
            table = enToRu
        default:
            return text
        }

        return String(text.map { table[$0] ?? $0 })
    }

    public func toggleRuEn(_ text: String) -> String {
        toggleRuEnWithTarget(text).text
    }

    public func toggleRuEnWithTarget(_ text: String) -> LayoutConversionResult {
        let layouts = text.compactMap(characterLayout)
        let hasRussian = layouts.contains(.ru)
        let hasEnglish = layouts.contains(.en)

        if hasRussian && hasEnglish {
            let target = layouts.first ?? .en
            let converted = String(text.enumerated().map { index, character in
                guard let layout = characterLayout(character), layout != target else {
                    return convertLayoutSymbolIfEmbedded(
                        character,
                        at: index,
                        in: text,
                        target: target
                    )
                }
                switch target {
                case .en:
                    return ruToEn[character] ?? character
                case .ru:
                    return enToRu[character] ?? character
                default:
                    return character
                }
            })
            return LayoutConversionResult(text: converted, targetLayout: target)
        }

        if hasRussian {
            return LayoutConversionResult(
                text: convertContextually(text, from: .ru, to: .en),
                targetLayout: .en
            )
        }

        if hasEnglish {
            return LayoutConversionResult(
                text: convertContextually(text, from: .en, to: .ru),
                targetLayout: .ru
            )
        }

        return LayoutConversionResult(text: text, targetLayout: nil)
    }

    public func toggleSelection(_ text: String) -> LayoutConversionResult {
        var converted = ""
        var token = ""
        var targetLayouts: Set<KeyboardLayout> = []

        func flushToken() {
            guard !token.isEmpty else {
                return
            }

            let result = toggleRuEnWithTarget(token)
            converted += result.text
            if let targetLayout = result.targetLayout {
                targetLayouts.insert(targetLayout)
            }
            token = ""
        }

        for character in text {
            if character.isWhitespace {
                flushToken()
                converted.append(character)
            } else {
                token.append(character)
            }
        }
        flushToken()

        return LayoutConversionResult(
            text: converted,
            targetLayout: targetLayouts.count == 1 ? targetLayouts.first : nil
        )
    }

    private func characterLayout(_ character: Character) -> KeyboardLayout? {
        if ruToEn[character] != nil, character.isLetter {
            return .ru
        }
        if enToRu[character] != nil, character.isLetter {
            return .en
        }
        return nil
    }

    private func convertContextually(
        _ text: String,
        from source: KeyboardLayout,
        to target: KeyboardLayout
    ) -> String {
        let table = source == .ru ? ruToEn : enToRu
        return String(text.enumerated().map { index, character in
            if characterLayout(character) != nil {
                return table[character] ?? character
            }
            return convertLayoutSymbolIfEmbedded(
                character,
                at: index,
                in: text,
                target: target
            )
        })
    }

    private func convertLayoutSymbolIfEmbedded(
        _ character: Character,
        at index: Int,
        in text: String,
        target: KeyboardLayout
    ) -> Character {
        let characters = Array(text)
        guard index + 1 < characters.count,
              !characters[index + 1].isWhitespace else {
            return character
        }

        let hasPreviousTokenCharacter = index > 0
            && !characters[index - 1].isWhitespace
        let sourceLayout: KeyboardLayout = target == .ru ? .en : .ru
        let nextCharacterUsesSourceLayout = characterLayout(characters[index + 1]) == sourceLayout
        guard hasPreviousTokenCharacter || nextCharacterUsesSourceLayout else {
            return character
        }

        if (character == "'" || character == "\""),
           characters[(index + 1)...].contains(character) {
            return character
        }

        switch target {
        case .ru:
            return enToRu[character] ?? character
        case .en:
            return ruToEn[character] ?? character
        default:
            return character
        }
    }
}
