# CR-KS-012 - GUI Установка И Автообновление

## Статус

Implemented and locally verified on 2026-06-20. Публичная автоустановка
активируется после добавления Developer ID/notarization secrets в GitHub.

## Требования

- первая установка не требует Terminal;
- приложение само предлагает перенос в `/Applications`;
- проверка и установка updates управляются из UI;
- auto check и auto install имеют отдельные toggles;
- невалидная подпись никогда не меняет установленный app;
- replacement имеет readiness-handshake, backup и rollback;
- release publishing не хранит секреты в repo.

## Acceptance Criteria

- [x] `KeySwitch-0.5.0.zip` собран и повторно распакован.
- [x] In-app installer копирует app в `/Applications` без Terminal.
- [x] Update checker работает при старте и по timer.
- [x] Автоустановка включается и выключается из UI.
- [x] Bundle ID, version, full signature и designated requirement проверяются.
- [x] Readiness-handshake passed.
- [x] Valid update replacement passed.
- [x] Tampered update rejected; target unchanged.
- [x] `100/100` deterministic automated tests passed.
- [ ] Developer ID GitHub Actions secrets configured.
- [ ] First notarized `v0.5.0` release published.
