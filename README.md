# KeySwitch

KeySwitch is a native macOS utility for text input control, layout conversion, hotkey snippets, and app-aware rules.

It is designed as a modular system: the input engine, rule engine, snippet registry, and UI are separated so the project can grow toward assistant integrations, spelling, password workflows, and local AI without turning into a monolith.

## What it does

- Convert the last typed word between keyboard layouts.
- Convert the last completed word after space.
- Convert selected text.
- Use a clipboard fallback for selected text in compatible browser, Electron,
  and messenger input fields when direct Accessibility replacement is unavailable.
- Switch input layout with a user-defined hotkey.
- Convert text case:
  - upper to lower;
  - lower to upper;
  - selection-only conversion.
- Trigger saved text snippets from hotkeys.
- Apply rules by app, snippet, or snippet group.
- Keep password and secure-input contexts protected.
- Start automatically at login.
- Enforce a single running instance to prevent duplicate hotkey execution.

## Current status

MVP-1 is implemented and tested.

- macOS menu bar app.
- Settings window with hotkey, snippets, rules, applications, permissions, diagnostics, and password sections.
- Launch at Login support.
- Accessibility and Input Monitoring aware runtime.
- Safe handling for password fields and secure input.
- Local storage for configuration.
- Keychain-backed storage for sensitive snippet bodies.
- Import/export of settings without exposing sensitive snippet content.

## Publicly visible scope

The current public release is focused on manual control, not silent auto-correction.

Supported workflows:

- explicit hotkey-driven conversion;
- selection conversion;
- snippet insertion;
- app-specific behavior;
- safe disabled mode in protected fields.

Planned later:

- orthography controls;
- date and time recognition for calendar handoff;
- external assistant integrations;
- local AI modules;
- password provider expansion beyond Apple Passwords workflow.

## macOS requirements

KeySwitch depends on native macOS permissions for full functionality:

- Input Monitoring for global keyboard observation.
- Accessibility for text manipulation and selected-text operations.
- Launch at Login for automatic startup.

In password fields or secure input contexts, KeySwitch intentionally disables text handling.

Selected-text conversion cannot be guaranteed in applications that block
Accessibility, copying, or synthetic paste, including protected fields, remote
desktop sessions, games, and custom canvas controls.

When direct Accessibility access is unavailable, last-word replacement is
performed only after the selected source text is copied and verified. KeySwitch
cancels the operation instead of deleting unverified surrounding text.

## Build

```bash
swift build
```

## Test

```bash
swift test
```

## Run

```bash
swift run keyswitch
```

## Install

Download `KeySwitch-<version>.zip` or the DMG from GitHub Releases. When
`KeySwitch.app` is launched outside `/Applications`, it offers to install and
relaunch itself from `/Applications`; Terminal is not required. Launch at Login
is enabled on first installed launch.

Developer installation with stable local signing:

```bash
./scripts/keyswitch/install_app.sh
```

Create a user-facing DMG:

```bash
./scripts/keyswitch/package_dmg.sh
```

The ZIP release is also the archive consumed by the built-in updater.

## Updates

The `Updates` settings screen controls automatic checks and automatic
installation from `drumsolo89/KeySwitch`. A separate signed helper validates the
downloaded app's bundle ID, version, complete code signature, and designated
requirement before staging an atomic replacement. Failed updates leave the
installed app unchanged and preserve a rollback copy. Public releases contain
notarized ZIP and DMG artifacts plus SHA-256 checksums; signing credentials stay
in the release environment and are never stored in this repository.

## Password boundary

KeySwitch remains resident when an already signed-in user session is locked and
resumes its enabled modules after unlock. While the session is locked, event
monitoring stops and text buffers are cleared. The protected macOS login and
unlock screens do not expose their hotkeys or password fields to user-session
applications. Conversion and snippets remain blocked in Secure Input and
password fields; Apple Passwords handles password AutoFill after unlock.

A shortcut cannot retrieve or type the macOS account password on the protected
unlock screen without keeping that credential in a privileged HID component or
configuration. KeySwitch does not implement that authentication bypass.

## Project structure

- `Sources/KeySwitchCore` - layout conversion, hotkeys, rules, snippets, runtime models.
- `Sources/KeySwitchApp` - macOS app, settings UI, permissions, runtime integration, persistence.
- `Tests` - unit tests for conversion, routing, rules, secure input, and storage behavior.

## Roadmap

- MVP-1: stable text conversion, snippets, rules, permissions, and safe startup.
- MVP-2: spelling controls, date/time recognition, assistant hooks, local AI integration.
- Future: additional password providers, richer automation, and more advanced app/site rules.

## Release notes

See [RELEASE_NOTES.md](RELEASE_NOTES.md) for the current public release summary.
