# CR-KS-011 - Ввод Пароля По Сочетанию На Lock Screen

## Статус

Blocked by the macOS authentication boundary. Приоритет высокий, но
реализация в user-session application не может выполнить acceptance criteria.

## Запрос

Нажать, например, `Ctrl+-` на экране разблокировки и заполнить
пароль macOS.

## Результат Анализа

- `loginwindow` включает Secure Event Input;
- keyboard input передаётся только фокусному защищённому процессу;
- KeySwitch `CGEventTap` и Carbon hotkeys не являются authentication provider;
- Apple Passwords не предоставляет third-party API для извлечения macOS
  account password;
- LocalAuthentication может аутентифицировать действие в приложении, но
  не разблокирует `loginwindow` по запросу этого приложения.

## Karabiner Reference

Текущее правило `Ctrl+-` в локальном Karabiner использует
`shell_command`. Оно может вставлять текст в обычной сессии, но не становится
штатным macOS unlock provider.

VirtualHID может эмулировать физическую клавиатуру, но для ввода
пароля его необходимо заранее сохранить или закодировать. Это делает
известное сочетание фактическим bypass аутентификации.

## Принятое Решение

KeySwitch не хранит и не эмулирует macOS account password.
Поддерживаемые варианты: Touch ID, Apple Watch unlock и ручной ввод.
