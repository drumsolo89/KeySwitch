# KeySwitch - Установка И Обновления

## Release Artifacts

```text
apps/keyswitch/Assets/AppIcon-1024.png
apps/keyswitch/packaging/AppIcon.icns
apps/keyswitch/dist/KeySwitch.app
apps/keyswitch/dist/KeySwitch-<version>.dmg
apps/keyswitch/dist/KeySwitch-<version>.dmg.sha256
```

## Локальная Установка

```bash
./scripts/keyswitch/install_app.sh
./scripts/keyswitch/verify_installed_app.sh
```

Installer выполняет backup текущего приложения, останавливает все старые
экземпляры, устанавливает новый bundle, запускает его, проверяет один процесс и
Launch at Login. Pending approval не оставляет KeySwitch выключенным: приложение
продолжает работать, а installer открывает Login Items.

## DMG

```bash
./scripts/keyswitch/package_dmg.sh
./scripts/keyswitch/verify_release_artifacts.sh
```

Для локальной ad-hoc проверки:

```bash
KEYSWITCH_ALLOW_ADHOC=1 ./scripts/keyswitch/package_dmg.sh
```

Ad-hoc DMG не является публичным релизом и не проходит Gatekeeper distribution.

## Developer ID И Notarization

```bash
export KEYSWITCH_CODESIGN_IDENTITY='Developer ID Application: ...'
export KEYSWITCH_NOTARY_PROFILE='keyswitch-notary'
./scripts/keyswitch/package_dmg.sh
```

`KEYSWITCH_NOTARY_PROFILE` создаётся один раз через `xcrun notarytool
store-credentials`. Сертификат, Apple ID credentials и закрытые ключи не
сохраняются в проекте.

## GitHub Release Checklist

- tag совпадает с `CFBundleShortVersionString`, формат `vX.Y.Z`;
- build number увеличен;
- DMG подписан Developer ID и notarized;
- stapler validation passed;
- SHA-256 checksum опубликован рядом;
- release notes заполнены;
- clean-machine install и Launch at Login smoke passed.

## Update Architecture

### MVP-1.1

- UI выполняет ручную проверку GitHub Releases;
- приложение сравнивает версии локально;
- установка выполняется из подписанного DMG;
- failures не влияют на layout/snippet runtime.

### MVP-1.2

- добавить Sparkle 2 как adapter модуля Updates;
- appcast публиковать рядом с GitHub Releases;
- update archive подписывать отдельным Sparkle EdDSA ключом;
- включить периодическую проверку с пользовательским toggle;
- установка только после явного подтверждения;
- предусмотреть rollback на предыдущий notarized release.

## Launch At Login

KeySwitch запускается после входа пользователя в учётную запись macOS через
`SMAppService.mainApp`. Это не означает работу на системном login screen: до
авторизации пользователя приложение и его hotkeys отсутствуют.

## Password Flow

В password fields и при Secure Input KeySwitch ничего не читает и не вставляет.
Обход этого ограничения через clipboard создаёт утечку в clipboard history и
не принимается. Рекомендуемый сценарий: Apple Passwords AutoFill; KeySwitch
может хранить и вводить только несекретные логины/идентификаторы как сниппеты.
