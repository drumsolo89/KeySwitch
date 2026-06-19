public enum ModifierKey: String, Codable, Sendable, CaseIterable, Identifiable {
    case control
    case shift
    case option
    case command
    case capsLock

    public var id: Self { self }
}

public enum HotkeyInputPhase: String, Codable, Sendable {
    case modifierDown
    case modifierUp
    case keyDown
}

public struct HotkeyInputEvent: Equatable, Sendable {
    public var phase: HotkeyInputPhase
    public var modifier: ModifierKey?
    public var timestampMilliseconds: Int

    public init(phase: HotkeyInputPhase, modifier: ModifierKey? = nil, timestampMilliseconds: Int) {
        self.phase = phase
        self.modifier = modifier
        self.timestampMilliseconds = timestampMilliseconds
    }
}

public struct HotkeyDetection: Equatable, Sendable {
    public var modifier: ModifierKey
    public var durationMilliseconds: Int

    public init(modifier: ModifierKey, durationMilliseconds: Int) {
        self.modifier = modifier
        self.durationMilliseconds = durationMilliseconds
    }
}

public struct ModifierTapDetector: Sendable {
    private let target: ModifierKey
    private let maxTapMilliseconds: Int
    private var downAtMilliseconds: Int?
    private var cancelled = false

    public init(target: ModifierKey, maxTapMilliseconds: Int = 220) {
        self.target = target
        self.maxTapMilliseconds = maxTapMilliseconds
    }

    public mutating func ingest(_ event: HotkeyInputEvent) -> HotkeyDetection? {
        switch event.phase {
        case .modifierDown:
            if event.modifier == target {
                downAtMilliseconds = event.timestampMilliseconds
                cancelled = false
            } else if downAtMilliseconds != nil {
                cancelled = true
            }
            return nil

        case .keyDown:
            if downAtMilliseconds != nil {
                cancelled = true
            }
            return nil

        case .modifierUp:
            guard event.modifier == target, let downAtMilliseconds else {
                return nil
            }
            defer {
                self.downAtMilliseconds = nil
                self.cancelled = false
            }

            let duration = event.timestampMilliseconds - downAtMilliseconds
            guard !cancelled, duration >= 0, duration <= maxTapMilliseconds else {
                return nil
            }

            return HotkeyDetection(modifier: target, durationMilliseconds: duration)
        }
    }
}
