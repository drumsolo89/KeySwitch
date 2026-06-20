# KeySwitch Release Notes

## 0.5.0

- Added an in-app installer for copies launched outside `/Applications`.
- Added automatic update checks and optional automatic installation.
- Update archives are accepted only when bundle ID, release version, full code
  signature, and designated requirement match the installed KeySwitch.
- Added a separately signed updater helper with rollback and local backup.
- Added a ZIP release artifact that installs without Terminal and remains usable
  alongside the DMG distribution flow.

## 0.4.1

- KeySwitch remains resident when the current macOS user session is locked.
- Global event monitoring and registered shortcuts stop while the session is
  inactive and resume after unlock if KeySwitch was enabled before locking.
- Word and Undo buffers are cleared on lock to avoid retaining sensitive text.
- The protected macOS unlock screen remains outside KeySwitch: macOS does not
  expose its hotkeys or password field to user-session applications.
- Session lifecycle policy is covered by automated tests.

## 0.4.0

- Добавлен пользовательский DMG с переносом приложения в `Applications`.
- Installer больше не оставляет приложение остановленным при проблеме Launch
  at Login: сначала запускает KeySwitch, затем регистрирует и проверяет startup.
- Добавлена app icon pipeline и бренд-иконка KeySwitch.
- В настройках появился отдельный модуль проверки обновлений через GitHub
  Releases; сравнение версий покрыто unit tests.
- Подготовлен Developer ID/notarization-ready release flow без секретов в repo.
- Экран входа macOS остаётся недоступным: KeySwitch запускается только после
  входа пользователя; password fields обслуживаются Apple Passwords.

## 0.3.5

- Выделенный текст конвертируется отдельно по каждому слову:
  `hello world -> руддщ цщкдв` и
  `ghbdtn цщкдв! -> привет world!`.
- Пробелы, табуляция, переносы строк и завершающая пунктуация сохраняются.
- Одно смешанное слово продолжает нормализоваться по первому буквенному
  фрагменту: `helдщ -> hello`.
- После однородного результата раскладка синхронизируется с результатом; для
  смешанного RU/EN-результата текущая раскладка не меняется.
- Clipboard/Accessibility integration и защита соседнего текста сохранены.
- 91 deterministic automated test passed.

## 0.3.4

- Исправлено многократное выполнение одного `Ctrl` и `Ctrl+-`: приложение
  захватывает межпроцессный lock до создания hotkey monitor, второй экземпляр
  немедленно завершается.
- Installer останавливает все старые экземпляры, отключает legacy dev
  LaunchAgent и проверяет, что после установки работает ровно один процесс.
- Замена слова без доступного AX target больше не удаляет символы вслепую:
  KeySwitch копирует фактически выделенный диапазон и выполняет paste только при
  точном совпадении с ожидаемым исходным текстом.
- Непроверяемая операция и Undo отменяются без изменения текста.
- Clipboard-тесты отделены от нестабильного macOS XPC и используют in-memory
  test store; production продолжает использовать `NSPasteboard`.
- Добавлен сложный сценарий:
  `привет ljhjujq lheu как втои дела? -> привет дорогой друг как втои дела?`.
- 84 deterministic automated tests passed twice. Системная проверка input source
  выполняется отдельно в пользовательской сессии.

## 0.3.3

- Добавлена универсальная конвертация выделенного текста в Telegram,
  браузерных редакторах и других полях, где полный текст недоступен через AX.
- Основной AX-маршрут дополнен безопасным fallback `Cmd+C -> convert -> Cmd+V`.
- Исходный clipboard восстанавливается, но более новое значение пользователя не
  перезаписывается.
- Время ожидания медленных web/Electron полей увеличено до 400 миллисекунд.
- Исправлено контекстное преобразование апострофа в начале ошибочно набранного
  слова: `ghdtn 'nj yfdfkmysq -> првет это навальный`.
- Парные одинарные и двойные кавычки сохраняются.
- 81 automated test passed.

## 0.3.2

- Исправлен режим сниппета `Печатать`, который в Telegram мог превращать
  `DemoCase070589` в `<искажённый текст>` при активной русской раскладке.
- Все legacy-режимы сниппета теперь используют layout-independent paste с
  восстановлением предыдущего clipboard.
- Ненадежная Unicode-эмуляция через виртуальную клавишу `A` удалена.
- Добавлены тесты точного mixed-case текста и стратегии всех режимов.
- 76 automated tests passed.

## 0.3.1

- Исправлено повторное срабатывание конвертации после вставки сниппета через
  `Ctrl+-`.
- Добавлена изоляция зарегистрированных сочетаний от single-modifier tap.
- После успешной вставки сниппета очищается буфер последнего слова.
- Добавлены регрессионные тесты асинхронного порядка событий и сохранения
  регистра `DemoCase070589 -> ВуьщСфыу070589`.
- 74 automated tests passed.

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
