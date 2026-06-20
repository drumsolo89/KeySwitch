# KeySwitch Release Notes

## 0.3.2

- Fixed Telegram snippet corruption where `DrumSolo070589` could become
  `фффmффlф070589` under the Russian input source.
- Removed synthetic Unicode typing through virtual key `A` from snippet
  execution.
- All legacy snippet modes now use layout-independent paste with clipboard
  restoration.
- Added regression tests for exact mixed-case text and every legacy mode.
- 76 automated tests pass.

## 0.3.1

- Fixed `Ctrl+-` snippet shortcuts triggering an additional single-`Ctrl`
  layout conversion when the modifier was released.
- Reset the last-word buffer after successful snippet insertion.
- Added regression coverage for asynchronous shortcut event ordering.
- Added explicit case-preservation coverage for
  `DrumSolo070589 -> ВкгьЫщдщ070589`.
- 74 automated tests pass.

## 0.3.0

This release turns KeySwitch into a usable standalone macOS app.

### Highlights

- automatic startup with Launch at Login;
- menu bar app with settings UI;
- configurable hotkeys;
- last-word and last-completed-word conversion;
- selected text conversion;
- case conversion;
- hotkey snippets;
- app and snippet-group rules;
- password-safe behavior;
- Keychain-backed storage for sensitive snippet bodies;
- import/export of settings;
- diagnostics and smoke-check views;
- release packaging and verification flow.

### Important behavior

- KeySwitch works through system permissions.
- Protected password fields and secure input contexts are intentionally blocked.
- Sensitive snippet bodies are not exported in plain form.
- The app is designed to be modular and extendable.

### Validation

- automated unit tests pass;
- live smoke checks were performed on macOS;
- the app can be installed and launched from startup.

### Notes for GitHub publication

For a public repository, keep the README focused on:

- what the app does;
- what it does not do;
- macOS requirements;
- build and test commands;
- future roadmap.

Do not publish private keys, tokens, personal settings archives, or machine-specific logs.
