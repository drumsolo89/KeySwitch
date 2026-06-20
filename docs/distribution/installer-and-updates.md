# KeySwitch - Установка И Обновления

## Release Artifacts

```text
apps/keyswitch/Assets/AppIcon-1024.png
apps/keyswitch/packaging/AppIcon.icns
apps/keyswitch/dist/KeySwitch.app
apps/keyswitch/dist/KeySwitch-<version>.zip
apps/keyswitch/dist/KeySwitch-<version>.zip.sha256
apps/keyswitch/dist/KeySwitch-<version>.dmg
apps/keyswitch/dist/KeySwitch-<version>.dmg.sha256
```

## Локальная Установка

Пользовательский flow не требует Terminal:

1. Скачать ZIP или DMG из GitHub Releases.
2. Запустить `KeySwitch.app`.
3. Нажать `Установить` в окне KeySwitch.
4. Приложение копирует проверенный bundle в `/Applications`,
   перезапускается и регистрирует Launch at Login.

Командный flow остаётся только для разработки:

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

## ZIP

```bash
./scripts/keyswitch/package_release_zip.sh
./scripts/keyswitch/test_update_installer.sh
```

ZIP содержит `KeySwitch.app` с `Contents/Helpers/KeySwitchUpdater`.
Это основной asset для in-app update и альтернативный канал первой
установки.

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
- ZIP и DMG опубликованы в одном release;
- designated requirement ZIP-app совпадает с установленным app.

## Update Architecture

1. `UpdateService` проверяет GitHub Release при старте и каждые 6 часов.
2. Пользователь может отключить automatic check и automatic install.
3. Загружается только `KeySwitch-<version>.zip`.
4. Проверяются bundle ID, version, full code signature и designated requirement
   текущей установки.
5. Helper готовит staging и только после readiness-handshake основное
   приложение завершается.
6. Предыдущий app атомарно восстанавливается при ошибке замены.

GitHub Actions workflow `.github/workflows/release.yml` выполняет Developer ID
signing, notarization, ZIP/DMG packaging и release upload. Секреты передаются
только через GitHub Actions Secrets.

## Launch At Login

KeySwitch запускается после входа пользователя в учётную запись macOS через
`SMAppService.mainApp`. Это не означает работу на системном login screen: до
авторизации пользователя приложение и его hotkeys отсутствуют.

## Password Flow

В password fields и при Secure Input KeySwitch ничего не читает и не вставляет.
Обход этого ограничения через clipboard создаёт утечку в clipboard history и
не принимается. Рекомендуемый сценарий: Apple Passwords AutoFill; KeySwitch
может хранить и вводить только несекретные логины/идентификаторы как сниппеты.
