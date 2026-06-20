#!/usr/bin/env swift

import AppKit
import ApplicationServices
import Carbon
import CoreGraphics
import Foundation

struct CaseResult: Codable {
    let bundleIdentifier: String
    let source: String
    let expected: String
    let actual: String?
    let expectedLayout: String
    let actualLayout: String?
    let role: String?
    let passed: Bool
    let error: String?
}

enum SelectionMode: String {
    case cursor
    case all
}

let arguments = Dictionary(
    uniqueKeysWithValues: stride(from: 1, to: CommandLine.arguments.count - 1, by: 2).map {
        (CommandLine.arguments[$0], CommandLine.arguments[$0 + 1])
    }
)

guard let bundleIdentifier = arguments["--bundle"],
      let sourceText = arguments["--source"],
      let expectedText = arguments["--expected"],
      let expectedLayout = arguments["--layout"],
      let selectionMode = SelectionMode(rawValue: arguments["--selection"] ?? "cursor") else {
    fputs(
        "usage: live_compatibility_smoke.swift --bundle ID --source TEXT --expected TEXT --layout en|ru [--selection cursor|all] [--shortcut cmd-l|cmd-f|cmd-n]\n",
        stderr
    )
    exit(2)
}

func emit(
    actual: String? = nil,
    actualLayout: String? = nil,
    role: String? = nil,
    error: String? = nil
) -> Never {
    let result = CaseResult(
        bundleIdentifier: bundleIdentifier,
        source: sourceText,
        expected: expectedText,
        actual: actual,
        expectedLayout: expectedLayout,
        actualLayout: actualLayout,
        role: role,
        passed: actual == expectedText
            && (expectedLayout == "any" || actualLayout == expectedLayout)
            && error == nil,
        error: error
    )
    let data = try! JSONEncoder().encode(result)
    print(String(data: data, encoding: .utf8)!)
    exit(result.passed ? 0 : 1)
}

func postKey(_ keyCode: CGKeyCode, flags: CGEventFlags = []) {
    let source = CGEventSource(stateID: .hidSystemState)
    let down = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: true)
    let up = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: false)
    down?.flags = flags
    up?.flags = flags
    down?.post(tap: .cghidEventTap)
    usleep(60_000)
    up?.post(tap: .cghidEventTap)
    usleep(120_000)
}

func postShortcut(_ shortcut: String) {
    switch shortcut {
    case "cmd-l":
        postKey(0x25, flags: .maskCommand)
    case "cmd-f":
        postKey(0x03, flags: .maskCommand)
    case "cmd-n":
        postKey(0x2D, flags: .maskCommand)
    default:
        break
    }
}

func postControlTap() {
    let source = CGEventSource(stateID: .hidSystemState)
    let down = CGEvent(keyboardEventSource: source, virtualKey: 0x3B, keyDown: true)
    down?.flags = .maskControl
    down?.post(tap: .cghidEventTap)
    usleep(90_000)
    let up = CGEvent(keyboardEventSource: source, virtualKey: 0x3B, keyDown: false)
    up?.post(tap: .cghidEventTap)
}

func postConfiguredTrigger(_ trigger: String) {
    switch trigger {
    case "ctrl-option-8":
        postKey(0x1C, flags: [.maskControl, .maskAlternate])
    case "ctrl-option-9":
        postKey(0x19, flags: [.maskControl, .maskAlternate])
    default:
        postControlTap()
    }
}

func copyAttribute(_ element: AXUIElement, _ attribute: String) -> CFTypeRef? {
    var value: CFTypeRef?
    guard AXUIElementCopyAttributeValue(
        element,
        attribute as CFString,
        &value
    ) == .success else {
        return nil
    }
    return value
}

func focusedElement() -> AXUIElement? {
    let systemWide = AXUIElementCreateSystemWide()
    guard let value = copyAttribute(systemWide, kAXFocusedUIElementAttribute),
          CFGetTypeID(value) == AXUIElementGetTypeID() else {
        return nil
    }
    return unsafeDowncast(value, to: AXUIElement.self)
}

func setRange(_ range: CFRange, on element: AXUIElement) -> Bool {
    var mutableRange = range
    guard let value = AXValueCreate(.cfRange, &mutableRange) else {
        return false
    }
    return AXUIElementSetAttributeValue(
        element,
        kAXSelectedTextRangeAttribute as CFString,
        value
    ) == .success
}

func setText(_ text: String, on element: AXUIElement) -> Bool {
    if AXUIElementSetAttributeValue(
        element,
        kAXValueAttribute as CFString,
        text as CFString
    ) == .success {
        return true
    }

    let existing = (copyAttribute(element, kAXValueAttribute) as? String) ?? ""
    guard setRange(
        CFRange(location: 0, length: (existing as NSString).length),
        on: element
    ) else {
        return false
    }
    return AXUIElementSetAttributeValue(
        element,
        kAXSelectedTextAttribute as CFString,
        text as CFString
    ) == .success
}

func property<T>(_ source: TISInputSource, _ key: CFString) -> T? {
    guard let pointer = TISGetInputSourceProperty(source, key) else {
        return nil
    }
    return Unmanaged<CFTypeRef>.fromOpaque(pointer).takeUnretainedValue() as? T
}

func currentLayout() -> String? {
    guard let source = TISCopyCurrentKeyboardInputSource()?.takeRetainedValue() else {
        return nil
    }
    let languages: [String] = property(source, kTISPropertyInputSourceLanguages) ?? []
    if languages.contains(where: { $0 == "ru" || $0.hasPrefix("ru_") }) {
        return "ru"
    }
    if languages.contains(where: { $0 == "en" || $0.hasPrefix("en_") }) {
        return "en"
    }
    return nil
}

guard AXIsProcessTrusted() else {
    emit(error: "Test runner has no Accessibility permission.")
}

guard let application = NSWorkspace.shared.runningApplications.first(
    where: { $0.bundleIdentifier == bundleIdentifier }
) else {
    emit(error: "Application is not running.")
}

guard application.activate(options: [.activateAllWindows]) else {
    emit(error: "Application activation failed.")
}

let applicationElement = AXUIElementCreateApplication(application.processIdentifier)
_ = AXUIElementSetAttributeValue(
    applicationElement,
    kAXFrontmostAttribute as CFString,
    kCFBooleanTrue
)
if let windowValue = copyAttribute(applicationElement, kAXFocusedWindowAttribute),
   CFGetTypeID(windowValue) == AXUIElementGetTypeID() {
    let window = unsafeDowncast(windowValue, to: AXUIElement.self)
    _ = AXUIElementPerformAction(window, kAXRaiseAction as CFString)
}

let activationDeadline = Date().addingTimeInterval(4)
while NSWorkspace.shared.frontmostApplication?.bundleIdentifier != bundleIdentifier,
      Date() < activationDeadline {
    _ = application.activate(options: [.activateAllWindows])
    usleep(100_000)
}

guard NSWorkspace.shared.frontmostApplication?.bundleIdentifier == bundleIdentifier else {
    emit(error: "Application did not become frontmost.")
}

if let shortcut = arguments["--shortcut"] {
    postShortcut(shortcut)
    usleep(500_000)
}

guard let element = focusedElement() else {
    emit(error: "Focused accessibility element is unavailable.")
}

let role = copyAttribute(element, kAXRoleAttribute) as? String
guard setText(sourceText, on: element) else {
    emit(role: role, error: "Unable to prepare focused field through Accessibility.")
}

let sourceLength = (sourceText as NSString).length
let range: CFRange
switch selectionMode {
case .cursor:
    range = CFRange(location: sourceLength, length: 0)
case .all:
    range = CFRange(location: 0, length: sourceLength)
}

guard setRange(range, on: element) else {
    emit(role: role, error: "Unable to set selection range.")
}

usleep(300_000)
postConfiguredTrigger(arguments["--trigger"] ?? "control-tap")
usleep(500_000)

let actual = copyAttribute(element, kAXValueAttribute) as? String
let layoutDeadline = Date().addingTimeInterval(3)
while expectedLayout != "any",
      currentLayout() != expectedLayout,
      Date() < layoutDeadline {
    usleep(100_000)
}
emit(
    actual: actual,
    actualLayout: currentLayout(),
    role: role
)
