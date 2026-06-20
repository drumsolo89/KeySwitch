import SwiftUI
import AppKit
import KeySwitchCore
import UniformTypeIdentifiers

struct SettingsRootView: View {
    @ObservedObject var runtimeCoordinator: RuntimeCoordinator
    @ObservedObject var updateService: UpdateService
    @State private var selection: SettingsSection?

    init(runtimeCoordinator: RuntimeCoordinator, updateService: UpdateService) {
        self.runtimeCoordinator = runtimeCoordinator
        self.updateService = updateService
        _selection = State(
            initialValue: runtimeCoordinator.status.permissions.hasRuntimeMinimum ? .home : .permissions
        )
    }

    var body: some View {
        NavigationSplitView {
            List(selection: $selection) {
                ForEach(SettingsSection.allCases) { section in
                    NavigationLink(value: section) {
                        Label(section.title, systemImage: section.symbol)
                    }
                }
            }
            .navigationTitle("KeySwitch")
        } detail: {
            switch selection ?? .home {
            case .home:
                HomeSettingsView(
                    status: runtimeCoordinator.status,
                    currentLayoutTitle: runtimeCoordinator.currentLayoutTitle
                ) {
                    runtimeCoordinator.refresh()
                }
            case .hotkeys:
                HotkeysSettingsView(runtimeCoordinator: runtimeCoordinator)
            case .snippets:
                SnippetsSettingsView(runtimeCoordinator: runtimeCoordinator)
            case .rules:
                RulesSettingsView(runtimeCoordinator: runtimeCoordinator)
            case .applications:
                ApplicationsSettingsView(runtimeCoordinator: runtimeCoordinator)
            case .passwords:
                PasswordsSettingsView()
            case .transfer:
                SettingsTransferView(runtimeCoordinator: runtimeCoordinator)
            case .updates:
                UpdatesSettingsView(updateService: updateService)
            case .permissions:
                PermissionsSettingsView(runtimeCoordinator: runtimeCoordinator)
            case .diagnostics:
                DiagnosticsSettingsView(runtimeCoordinator: runtimeCoordinator)
            case .smoke:
                SmokeSettingsView(runtimeCoordinator: runtimeCoordinator)
            }
        }
        .frame(minWidth: 860, minHeight: 560)
    }
}

private enum SettingsSection: Hashable, CaseIterable, Identifiable {
    case home
    case hotkeys
    case snippets
    case rules
    case applications
    case passwords
    case transfer
    case updates
    case permissions
    case diagnostics
    case smoke

    var id: Self { self }

    var title: String {
        switch self {
        case .home: "Главная"
        case .hotkeys: "Сочетания клавиш"
        case .snippets: "Сниппеты"
        case .rules: "Правила"
        case .applications: "Приложения"
        case .passwords: "Пароли"
        case .transfer: "Импорт и экспорт"
        case .updates: "Обновления"
        case .permissions: "Разрешения"
        case .diagnostics: "Диагностика"
        case .smoke: "Проверка"
        }
    }

    var symbol: String {
        switch self {
        case .home: "house"
        case .hotkeys: "keyboard"
        case .snippets: "text.cursor"
        case .rules: "arrow.triangle.branch"
        case .applications: "app.badge"
        case .passwords: "key"
        case .transfer: "square.and.arrow.up.on.square"
        case .updates: "arrow.triangle.2.circlepath"
        case .permissions: "lock.shield"
        case .diagnostics: "stethoscope"
        case .smoke: "checklist"
        }
    }
}

private struct UpdatesSettingsView: View {
    @ObservedObject var updateService: UpdateService

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Обновления")
                .font(.largeTitle)
            Grid(alignment: .leading, horizontalSpacing: 24, verticalSpacing: 12) {
                GridRow {
                    Text("Установлена")
                        .foregroundStyle(.secondary)
                    Text(updateService.currentVersion)
                }
                GridRow {
                    Text("Канал")
                        .foregroundStyle(.secondary)
                    Text("Стабильный · GitHub Releases")
                }
            }

            updateStatus

            Toggle(
                "Автоматически проверять обновления",
                isOn: $updateService.automaticallyChecksForUpdates
            )
            Toggle(
                "Автоматически устанавливать проверенные обновления",
                isOn: $updateService.automaticallyInstallsUpdates
            )

            HStack(spacing: 12) {
                Button {
                    updateService.check()
                } label: {
                    Label("Проверить", systemImage: "arrow.clockwise")
                }
                .disabled(updateService.state == .checking)

                Button {
                    updateService.openReleases()
                } label: {
                    Label("Открыть релизы", systemImage: "safari")
                }
            }
            Spacer()
        }
        .padding(28)
    }

    @ViewBuilder
    private var updateStatus: some View {
        switch updateService.state {
        case .idle:
            EmptyView()
        case .checking:
            ProgressView("Проверка обновлений...")
        case .upToDate:
            Label("Установлена актуальная версия.", systemImage: "checkmark.circle.fill")
                .foregroundStyle(.green)
        case .available(let update):
            VStack(alignment: .leading, spacing: 10) {
                Label("Доступна версия \(update.version).", systemImage: "arrow.down.circle.fill")
                HStack {
                    Button("Скачать и установить") {
                        updateService.installAvailableUpdate()
                    }
                    Button("Описание релиза") {
                        updateService.openRelease(update.pageURL)
                    }
                }
            }
        case .downloading(let version):
            ProgressView("Загрузка KeySwitch \(version)...")
        case .preparing(let version):
            ProgressView("Проверка подписи KeySwitch \(version)...")
        case .installing(let version):
            ProgressView("Установка KeySwitch \(version)...")
        case .failed(let message):
            Label(message, systemImage: "exclamationmark.triangle")
                .foregroundStyle(.secondary)
        }
    }
}

private struct HomeSettingsView: View {
    let status: RuntimeStatus
    let currentLayoutTitle: String
    let refresh: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Главная")
                .font(.largeTitle)
            Grid(alignment: .leading, horizontalSpacing: 24, verticalSpacing: 12) {
                GridRow {
                    StatusMetric(title: "Статус", value: status.mode.rawValue)
                    StatusMetric(title: "Runtime", value: status.summary)
                }
                GridRow {
                    StatusMetric(title: "Раскладка", value: currentLayoutTitle)
                    StatusMetric(title: "Безопасность", value: "Пароли не сохраняются в открытом виде")
                }
            }
            Divider()
            HStack {
                Button("Обновить статус") {
                    refresh()
                }
            }
            Text("KeySwitch работает в menu bar. Настройки применяются сразу.")
                .foregroundStyle(.secondary)
            Spacer()
        }
        .padding(28)
    }
}

private struct SettingsTransferView: View {
    @ObservedObject var runtimeCoordinator: RuntimeCoordinator
    @State private var pendingArchive: SettingsArchive?
    @State private var localMessage: String?
    @State private var showImportConfirmation = false

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Импорт и экспорт")
                .font(.largeTitle)
            Text("Архив содержит сочетания клавиш, обычные сниппеты, группы, правила и профили приложений.")
                .foregroundStyle(.secondary)

            HStack(spacing: 12) {
                Button {
                    exportSettings()
                } label: {
                    Label("Экспортировать", systemImage: "square.and.arrow.up")
                }
                Button {
                    selectImport()
                } label: {
                    Label("Импортировать", systemImage: "square.and.arrow.down")
                }
            }

            Label(
                "Чувствительные сниппеты исключаются из экспорта и сохраняются локально при импорте.",
                systemImage: "lock.shield"
            )
            .foregroundStyle(.secondary)

            if let message = localMessage ?? runtimeCoordinator.settingsTransferMessage {
                Text(message)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(28)
        .alert("Применить импорт?", isPresented: $showImportConfirmation) {
            Button("Отмена", role: .cancel) {
                pendingArchive = nil
            }
            Button("Применить") {
                guard let pendingArchive else { return }
                if runtimeCoordinator.applyImport(pendingArchive) {
                    localMessage = runtimeCoordinator.settingsTransferMessage
                }
                self.pendingArchive = nil
            }
        } message: {
            Text(importSummary)
        }
    }

    private var importSummary: String {
        guard let archive = pendingArchive else {
            return "Архив не выбран."
        }
        return """
        Обычные сниппеты: \(archive.snippets.count)
        Группы: \(archive.snippetGroups.count)
        Правила: \(archive.rules.count)
        Профили приложений: \(archive.appProfiles.count)
        """
    }

    private func exportSettings() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "KeySwitch-settings.json"
        panel.canCreateDirectories = true
        guard panel.runModal() == .OK, let url = panel.url else {
            return
        }
        do {
            try runtimeCoordinator.exportSettings(to: url)
            localMessage = runtimeCoordinator.settingsTransferMessage
        } catch {
            localMessage = "Ошибка экспорта: \(error.localizedDescription)"
        }
    }

    private func selectImport() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        guard panel.runModal() == .OK, let url = panel.url else {
            return
        }
        do {
            pendingArchive = try runtimeCoordinator.previewImport(from: url)
            showImportConfirmation = true
        } catch {
            localMessage = "Ошибка импорта: \(error.localizedDescription)"
        }
    }
}

private struct PermissionsSettingsView: View {
    @ObservedObject var runtimeCoordinator: RuntimeCoordinator

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Разрешения")
                .font(.largeTitle)
            Text(runtimeCoordinator.status.summary)
                .foregroundStyle(.secondary)
            Text("После выдачи разрешений вернитесь в KeySwitch. Статус обновится автоматически, monitor запустится сам.")
                .foregroundStyle(.secondary)
            PermissionRow(result: runtimeCoordinator.status.permissions.accessibility) {
                runtimeCoordinator.openSettings(for: .accessibility)
            }
            PermissionRow(result: runtimeCoordinator.status.permissions.inputMonitoring) {
                runtimeCoordinator.openSettings(for: .inputMonitoring)
            }
            PermissionRow(result: runtimeCoordinator.status.permissions.launchAtLogin) {
                runtimeCoordinator.openSettings(for: .launchAtLogin)
            }
            HStack(spacing: 12) {
                Button("Запросить Accessibility") {
                    runtimeCoordinator.requestAccessibilityAccess()
                }
                Button("Запросить Input Monitoring") {
                    runtimeCoordinator.requestInputMonitoringAccess()
                }
            }
            Toggle(
                "Запускать KeySwitch при входе в macOS",
                isOn: Binding(
                    get: {
                        runtimeCoordinator.status.permissions.launchAtLogin.state == .granted
                    },
                    set: { runtimeCoordinator.setLaunchAtLoginEnabled($0) }
                )
            )
            .disabled(runtimeCoordinator.status.permissions.launchAtLogin.state == .notAvailable)
            Divider()
            Button("Повторить проверку") {
                runtimeCoordinator.refresh()
            }
            Spacer()
        }
        .padding(28)
    }
}

private struct HotkeysSettingsView: View {
    @ObservedObject var runtimeCoordinator: RuntimeCoordinator

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Сочетания клавиш")
                .font(.largeTitle)
            Text("Одиночное нажатие выбранного модификатора конвертирует текст и устанавливает раскладку результата.")
                .foregroundStyle(.secondary)

            Toggle(
                "Конвертация по одиночному нажатию",
                isOn: Binding(
                    get: { runtimeCoordinator.hotkeyRoutingSettings.controlTapConvertsLastWord },
                    set: { runtimeCoordinator.setControlTapConversionEnabled($0) }
                )
            )

            Picker(
                "Горячая клавиша",
                selection: Binding(
                    get: { runtimeCoordinator.hotkeyRoutingSettings.triggerModifier },
                    set: { runtimeCoordinator.setTriggerModifier($0) }
                )
            ) {
                ForEach(ModifierKey.allCases) { modifier in
                    Text(modifier.displayTitle).tag(modifier)
                }
            }

            Toggle(
                "Конвертировать выделенный текст",
                isOn: Binding(
                    get: { runtimeCoordinator.hotkeyRoutingSettings.convertSelection },
                    set: { runtimeCoordinator.setConvertSelectionEnabled($0) }
                )
            )

            Toggle(
                "Конвертировать слово после пробела",
                isOn: Binding(
                    get: { runtimeCoordinator.hotkeyRoutingSettings.convertCompletedWord },
                    set: { runtimeCoordinator.setConvertCompletedWordEnabled($0) }
                )
            )

            Toggle(
                "Переключать системную раскладку на язык результата",
                isOn: Binding(
                    get: { runtimeCoordinator.hotkeyRoutingSettings.switchLayoutAfterConversion },
                    set: { runtimeCoordinator.setSwitchLayoutAfterConversionEnabled($0) }
                )
            )

            Divider()

            Text("Регистр выделенного текста")
                .font(.headline)
            HStack {
                Button("ВЕРХНИЙ") {
                    runtimeCoordinator.transformSelection(.upper)
                }
                Button("нижний") {
                    runtimeCoordinator.transformSelection(.lower)
                }
                Button("Инверсия") {
                    runtimeCoordinator.transformSelection(.toggle)
                }
            }

            CaseShortcutEditor(
                title: "Верхний регистр",
                ownerId: "action.upperCase",
                defaultDescriptor: HotkeyDescriptor(
                    key: "u",
                    modifiers: ["control", "option", "shift"]
                ),
                hotkey: runtimeCoordinator.hotkeyRoutingSettings.upperCaseHotkey,
                issue: runtimeCoordinator.snippetRegistrationIssues["action.upperCase"],
                update: runtimeCoordinator.setUpperCaseHotkey
            )

            CaseShortcutEditor(
                title: "Нижний регистр",
                ownerId: "action.lowerCase",
                defaultDescriptor: HotkeyDescriptor(
                    key: "l",
                    modifiers: ["control", "option"]
                ),
                hotkey: runtimeCoordinator.hotkeyRoutingSettings.lowerCaseHotkey,
                issue: runtimeCoordinator.snippetRegistrationIssues["action.lowerCase"],
                update: runtimeCoordinator.setLowerCaseHotkey
            )

            CaseShortcutEditor(
                title: "Инверсия регистра",
                ownerId: "action.toggleCase",
                defaultDescriptor: HotkeyDescriptor(
                    key: "u",
                    modifiers: ["control", "option"]
                ),
                hotkey: runtimeCoordinator.hotkeyRoutingSettings.toggleCaseHotkey,
                issue: runtimeCoordinator.snippetRegistrationIssues["action.toggleCase"],
                update: runtimeCoordinator.setToggleCaseHotkey
            )

            HStack(spacing: 12) {
                Button(runtimeCoordinator.status.mode == .paused ? "Включить KeySwitch" : "Поставить на паузу") {
                    if runtimeCoordinator.status.mode == .paused {
                        runtimeCoordinator.resume()
                    } else {
                        runtimeCoordinator.pause()
                    }
                }
            }

            Picker(
                "Режим выполнения",
                selection: Binding(
                    get: { runtimeCoordinator.textExecutionMode },
                    set: { runtimeCoordinator.setTextExecutionMode($0) }
                )
            ) {
                ForEach(TextExecutionMode.allCases) { mode in
                    Text(mode.title).tag(mode)
                }
            }
            .pickerStyle(.segmented)

            Toggle(
                "Разрешить live-изменение текста",
                isOn: Binding(
                    get: { runtimeCoordinator.liveTextOperationsEnabled },
                    set: { runtimeCoordinator.setLiveTextOperationsEnabled($0) }
                )
            )

            Button("Undo последней операции") {
                runtimeCoordinator.undoLastTextOperation()
            }
            .disabled(runtimeCoordinator.lastUndoRecord == nil)

            Divider()

            Grid(alignment: .leading, horizontalSpacing: 18, verticalSpacing: 10) {
                GridRow {
                    Text("Действие")
                    Text("layout.convertLastWord")
                }
                GridRow {
                    Text("Триггер")
                    Text("\(runtimeCoordinator.hotkeyRoutingSettings.triggerModifier.displayTitle) tap")
                }
                GridRow {
                    Text("Runtime")
                    Text(runtimeCoordinator.status.mode.rawValue)
                }
                GridRow {
                    Text("Живой режим")
                    Text(runtimeCoordinator.liveTextOperationsEnabled ? "включён" : "выключен")
                }
                GridRow {
                    Text("Активное приложение")
                    Text(runtimeCoordinator.lastInputContext?.activeAppName ?? runtimeCoordinator.lastInputContext?.activeBundleId ?? "нет")
                }
                GridRow {
                    Text("Последний маршрут")
                    Text(runtimeCoordinator.lastHotkeyRouteResult?.decision.rawValue ?? "нет")
                }
                GridRow {
                    Text("Причина")
                    Text(runtimeCoordinator.lastHotkeyRouteResult?.reason ?? "нет")
                }
                GridRow {
                    Text("Последняя операция")
                    Text(runtimeCoordinator.lastTextExecutionResult?.summary ?? "нет")
                }
                GridRow {
                    Text("Undo")
                    Text(runtimeCoordinator.lastUndoRecord.map { "восстановить \($0.restoreText.count) символов" } ?? "нет")
                }
            }

            Text("Живое изменение требует включенного режима клавиатурной симуляции и отдельного live-toggle.")
                .foregroundStyle(.secondary)
            Spacer()
        }
        .padding(28)
    }

}

private struct CaseShortcutEditor: View {
    let title: String
    let ownerId: String
    let defaultDescriptor: HotkeyDescriptor
    let hotkey: HotkeyDescriptor?
    let issue: String?
    let update: (HotkeyDescriptor?) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Toggle(
                title,
                isOn: Binding(
                    get: { hotkey != nil },
                    set: { update($0 ? defaultDescriptor : nil) }
                )
            )
            if hotkey != nil {
                HStack {
                    TextField(
                        "Клавиша",
                        text: Binding(
                            get: { hotkey?.key ?? "" },
                            set: { key in
                                var descriptor = hotkey ?? defaultDescriptor
                                descriptor.key = key
                                update(descriptor)
                            }
                        )
                    )
                    .frame(width: 100)
                    modifierToggle("Control", value: "control")
                    modifierToggle("Option", value: "option")
                    modifierToggle("Shift", value: "shift")
                    modifierToggle("Command", value: "command")
                }
                if let issue {
                    Label(issue, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                }
            }
        }
    }

    private func modifierToggle(_ title: String, value: String) -> some View {
        Toggle(
            title,
            isOn: Binding(
                get: { hotkey?.modifiers.contains(value) ?? false },
                set: { enabled in
                    var descriptor = hotkey ?? defaultDescriptor
                    descriptor.modifiers.removeAll { $0 == value }
                    if enabled {
                        descriptor.modifiers.append(value)
                    }
                    update(descriptor)
                }
            )
        )
        .toggleStyle(.checkbox)
    }
}

private extension ModifierKey {
    var displayTitle: String {
        switch self {
        case .control: "Control"
        case .shift: "Shift"
        case .option: "Option"
        case .command: "Command"
        case .capsLock: "Caps Lock"
        }
    }
}

private struct PermissionRow: View {
    let result: PermissionCheckResult
    let openSettings: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Circle()
                .fill(color)
                .frame(width: 10, height: 10)
                .padding(.top, 6)
            VStack(alignment: .leading, spacing: 4) {
                Text(result.title)
                    .font(.headline)
                Text(result.detail)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if result.canOpenSystemSettings {
                Button("Открыть") {
                    openSettings()
                }
            }
        }
        .padding(14)
        .background(.background.secondary, in: RoundedRectangle(cornerRadius: 8))
    }

    private var color: Color {
        switch result.state {
        case .granted: .green
        case .deniedOrMissing: .red
        case .notAvailable: .orange
        case .unknown: .gray
        }
    }
}

private struct DiagnosticsSettingsView: View {
    @ObservedObject var runtimeCoordinator: RuntimeCoordinator

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Диагностика")
                .font(.largeTitle)
            Text("Панель диагностики для проверки обнаружения сочетаний, маршрутизации и контекста ввода.")
                .foregroundStyle(.secondary)

            HStack(spacing: 12) {
                Button(runtimeCoordinator.hotkeyMonitor.isRunning ? "Остановить монитор" : "Запустить монитор") {
                    if runtimeCoordinator.hotkeyMonitor.isRunning {
                        runtimeCoordinator.stopHotkeyMonitor()
                    } else {
                        runtimeCoordinator.startHotkeyMonitor()
                    }
                }
                Button("Обновить разрешения") {
                    runtimeCoordinator.refresh()
                }
            }

            Grid(alignment: .leading, horizontalSpacing: 18, verticalSpacing: 10) {
                GridRow {
                    Text("Monitor")
                    Text(runtimeCoordinator.hotkeyMonitor.isRunning ? "запущен" : "остановлен")
                }
                GridRow {
                    Text("Last detection")
                    if let detection = runtimeCoordinator.hotkeyMonitor.lastDetection {
                        Text("\(detection.modifier.rawValue), \(detection.durationMilliseconds) ms")
                    } else {
                        Text("нет")
                    }
                }
                GridRow {
                    Text("Последняя ошибка")
                    Text(runtimeCoordinator.hotkeyMonitor.lastError ?? "нет")
                }
                GridRow {
                    Text("Текущее слово")
                    Text(runtimeCoordinator.hotkeyMonitor.wordBufferSnapshot.currentWord.isEmpty ? "нет" : runtimeCoordinator.hotkeyMonitor.wordBufferSnapshot.currentWord)
                }
                GridRow {
                    Text("Завершённое слово")
                    Text(runtimeCoordinator.hotkeyMonitor.wordBufferSnapshot.completedWord ?? "нет")
                }
                GridRow {
                    Text("Последний маршрут")
                    Text(runtimeCoordinator.lastHotkeyRouteResult?.decision.rawValue ?? "нет")
                }
                GridRow {
                    Text("Причина")
                    Text(runtimeCoordinator.lastHotkeyRouteResult?.reason ?? "нет")
                }
                GridRow {
                    Text("События аудита")
                    Text("\(runtimeCoordinator.auditEvents.count)")
                }
                GridRow {
                    Text("Выполнение")
                    Text(runtimeCoordinator.lastTextExecutionResult?.summary ?? "нет")
                }
                GridRow {
                    Text("Активное приложение")
                    Text(runtimeCoordinator.lastInputContext?.activeAppName ?? runtimeCoordinator.lastInputContext?.activeBundleId ?? "нет")
                }
            }

            Text("Для проверки нажмите и отпустите выбранный модификатор. Удержание или сочетание с другой клавишей не должно считаться tap.")
                .foregroundStyle(.secondary)
            Spacer()
        }
        .padding(28)
    }
}

private struct SnippetsSettingsView: View {
    @ObservedObject var runtimeCoordinator: RuntimeCoordinator
    @State private var selectedId: String?
    @State private var selectedGroupId = "__all__"
    @State private var searchText = ""

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Сниппеты")
                    .font(.largeTitle)
                Spacer()
                Button {
                    selectedId = runtimeCoordinator.createSnippet(
                        groupId: selectedGroupId == "__all__" ? nil : selectedGroupId
                    )
                } label: {
                    Image(systemName: "plus")
                }
                .help("Создать сниппет")
                Button {
                    selectedGroupId = runtimeCoordinator.createSnippetGroup()
                } label: {
                    Image(systemName: "folder.badge.plus")
                }
                .help("Создать группу")
                Button {
                    guard let selectedId else { return }
                    runtimeCoordinator.deleteSnippet(id: selectedId)
                    self.selectedId = runtimeCoordinator.snippets.first?.id
                } label: {
                    Image(systemName: "trash")
                }
                .help("Удалить сниппет")
                .disabled(selectedId == nil)
            }
            .padding(20)

            Divider()

            HSplitView {
                VStack(spacing: 8) {
                    TextField("Поиск сниппетов", text: $searchText)
                        .textFieldStyle(.roundedBorder)
                        .padding(.horizontal, 10)

                    HStack {
                        Text("Группы")
                            .font(.headline)
                        Spacer()
                        Button {
                            selectedGroupId = runtimeCoordinator.createSnippetGroup()
                        } label: {
                            Image(systemName: "plus")
                        }
                        .buttonStyle(.borderless)
                        .help("Создать группу")
                        Button {
                            guard selectedGroupId != "__all__" else { return }
                            runtimeCoordinator.deleteSnippetGroup(id: selectedGroupId)
                            selectedGroupId = "__all__"
                        } label: {
                            Image(systemName: "minus")
                        }
                        .buttonStyle(.borderless)
                        .disabled(selectedGroupId == "__all__")
                        .help("Удалить группу")
                    }
                    .padding(.horizontal, 10)

                    List(selection: $selectedGroupId) {
                        Label("Все сниппеты", systemImage: "tray.full")
                            .tag("__all__")
                        ForEach(runtimeCoordinator.snippetGroups) { group in
                            Label(
                                group.title,
                                systemImage: group.enabled ? "folder" : "folder.badge.minus"
                            )
                            .tag(group.id)
                        }
                    }
                    .frame(minHeight: 100, maxHeight: 160)

                    if let binding = selectedGroupBinding {
                        HStack {
                            TextField(
                                "Название группы",
                                text: Binding(
                                    get: { binding.wrappedValue.title },
                                    set: { title in
                                        var group = binding.wrappedValue
                                        group.title = title
                                        binding.wrappedValue = group
                                    }
                                )
                            )
                            Toggle(
                                "Вкл.",
                                isOn: Binding(
                                    get: { binding.wrappedValue.enabled },
                                    set: { enabled in
                                        var group = binding.wrappedValue
                                        group.enabled = enabled
                                        binding.wrappedValue = group
                                    }
                                )
                            )
                                .toggleStyle(.checkbox)
                        }
                        .padding(.horizontal, 10)
                    }

                    Divider()

                    List(filteredSnippets, selection: $selectedId) { snippet in
                        HStack {
                            Image(systemName: snippet.enabled ? "bolt.fill" : "bolt.slash")
                                .foregroundStyle(snippet.enabled ? .green : .secondary)
                            VStack(alignment: .leading) {
                                Text(snippet.title)
                                Text(hotkeyLabel(snippet.hotkey))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .tag(snippet.id)
                    }
                }
                .frame(minWidth: 250)

                if let snippet = selectedSnippet {
                    SnippetEditorView(
                        snippet: snippet,
                        groups: runtimeCoordinator.snippetGroups,
                        issue: runtimeCoordinator.snippetRegistrationIssues[snippet.id],
                        storageIssue: runtimeCoordinator.snippetStorageIssue,
                        onSave: runtimeCoordinator.updateSnippet
                    )
                    .id(snippet.id)
                    .frame(minWidth: 460)
                } else {
                    ContentUnavailableView(
                        "Нет сниппетов",
                        systemImage: "text.badge.plus",
                        description: Text("Создайте сниппет и назначьте ему комбинацию клавиш.")
                    )
                    .frame(minWidth: 460)
                }
            }
        }
        .onAppear {
            if selectedId == nil {
                selectedId = runtimeCoordinator.snippets.first?.id
            }
        }
    }

    private var selectedSnippet: Snippet? {
        guard let selectedId else { return nil }
        return runtimeCoordinator.snippets.first { $0.id == selectedId }
    }

    private var selectedGroupBinding: Binding<SnippetGroup>? {
        guard let group = runtimeCoordinator.snippetGroups.first(where: {
            $0.id == selectedGroupId
        }) else {
            return nil
        }
        return Binding(
            get: {
                runtimeCoordinator.snippetGroups.first(where: {
                    $0.id == selectedGroupId
                }) ?? group
            },
            set: { updatedGroup in
                runtimeCoordinator.updateSnippetGroup(updatedGroup)
            }
        )
    }

    private var filteredSnippets: [Snippet] {
        runtimeCoordinator.snippets.filter { snippet in
            let matchesGroup = selectedGroupId == "__all__"
                || snippet.groupId == selectedGroupId
            let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
            let matchesSearch = query.isEmpty
                || snippet.title.localizedCaseInsensitiveContains(query)
                || snippet.body.localizedCaseInsensitiveContains(query)
            return matchesGroup && matchesSearch
        }
    }

    private func hotkeyLabel(_ descriptor: HotkeyDescriptor?) -> String {
        guard let descriptor else { return "Комбинация не назначена" }
        return (descriptor.modifiers + [descriptor.key]).joined(separator: " + ")
    }
}

private struct SnippetEditorView: View {
    let snippet: Snippet
    let groups: [SnippetGroup]
    let issue: String?
    let storageIssue: String?
    let onSave: (Snippet) -> Bool
    @State private var draft: Snippet
    @State private var baseline: Snippet

    init(
        snippet: Snippet,
        groups: [SnippetGroup],
        issue: String?,
        storageIssue: String?,
        onSave: @escaping (Snippet) -> Bool
    ) {
        self.snippet = snippet
        self.groups = groups
        self.issue = issue
        self.storageIssue = storageIssue
        self.onSave = onSave
        _draft = State(initialValue: snippet)
        _baseline = State(initialValue: snippet)
    }

    var body: some View {
        Form {
            HStack {
                if draft != baseline {
                    Label("Есть несохранённые изменения", systemImage: "circle.fill")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("Сохранить") {
                    save()
                }
                .keyboardShortcut("s", modifiers: .command)
                .disabled(draft == baseline)
            }

            TextField("Название", text: $draft.title)
            Toggle("Включен", isOn: $draft.enabled)
            Toggle("Чувствительные данные", isOn: $draft.sensitive)
            Picker("Группа", selection: $draft.groupId) {
                Text("Без группы").tag(String?.none)
                ForEach(groups) { group in
                    Text(group.title).tag(String?.some(group.id))
                }
            }

            LabeledContent("Режим вставки") {
                Text("Надежная вставка")
                    .foregroundStyle(.secondary)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Текст")
                TextEditor(text: $draft.body)
                    .font(.body.monospaced())
                    .frame(minHeight: 140)
                    .overlay {
                        RoundedRectangle(cornerRadius: 6)
                            .stroke(.separator)
                    }
            }

            Toggle(
                "Использовать горячую клавишу",
                isOn: Binding(
                    get: { draft.hotkey != nil },
                    set: {
                        draft.hotkey = $0
                            ? HotkeyDescriptor(key: "-", modifiers: ["control"])
                            : nil
                    }
                )
            )

            if draft.hotkey != nil {
                TextField(
                    "Клавиша",
                    text: Binding(
                        get: { draft.hotkey?.key ?? "" },
                        set: { draft.hotkey?.key = $0 }
                    )
                )
                HStack {
                    modifierToggle("Control", value: "control")
                    modifierToggle("Option", value: "option")
                    modifierToggle("Shift", value: "shift")
                    modifierToggle("Command", value: "command")
                }
                if let issue {
                    Label(issue, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                }
            }

            if let storageIssue {
                Label(storageIssue, systemImage: "exclamationmark.octagon.fill")
                    .foregroundStyle(.red)
            }
        }
        .formStyle(.grouped)
        .padding(12)
    }

    private func modifierToggle(_ title: String, value: String) -> some View {
        Toggle(
            title,
            isOn: Binding(
                get: { draft.hotkey?.modifiers.contains(value) ?? false },
                set: { enabled in
                    guard var hotkey = draft.hotkey else { return }
                    hotkey.modifiers.removeAll { $0 == value }
                    if enabled {
                        hotkey.modifiers.append(value)
                    }
                    draft.hotkey = hotkey
                }
            )
        )
        .toggleStyle(.checkbox)
    }

    private func save() {
        draft.insertionMode = .paste
        guard onSave(draft) else { return }
        baseline = draft
    }
}

private struct RulesSettingsView: View {
    @ObservedObject var runtimeCoordinator: RuntimeCoordinator
    @State private var selectedId: String?

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Правила")
                    .font(.largeTitle)
                Spacer()
                Button {
                    selectedId = runtimeCoordinator.createRule()
                } label: {
                    Image(systemName: "plus")
                }
                .help("Создать правило")
                Button {
                    guard let selectedId else { return }
                    runtimeCoordinator.deleteRule(id: selectedId)
                    self.selectedId = runtimeCoordinator.userRules.first?.id
                } label: {
                    Image(systemName: "trash")
                }
                .disabled(selectedId == nil)
            }
            .padding(20)
            Divider()
            HSplitView {
                List(runtimeCoordinator.userRules, selection: $selectedId) { rule in
                    VStack(alignment: .leading) {
                        Text(rule.title)
                        Text(rule.enabled ? rule.effect.rawValue : "выключено")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .tag(rule.id)
                }
                .frame(minWidth: 220)

                if let binding = selectedRuleBinding {
                    RuleEditorView(rule: binding)
                        .frame(minWidth: 460)
                } else {
                    ContentUnavailableView(
                        "Нет пользовательских правил",
                        systemImage: "list.bullet.rectangle",
                        description: Text("Системные правила безопасности действуют всегда.")
                    )
                    .frame(minWidth: 460)
                }
            }
        }
    }

    private var selectedRuleBinding: Binding<Rule>? {
        guard let selectedId,
              let rule = runtimeCoordinator.userRules.first(where: { $0.id == selectedId }) else {
            return nil
        }
        return Binding(
            get: {
                runtimeCoordinator.userRules.first(where: { $0.id == selectedId }) ?? rule
            },
            set: { runtimeCoordinator.updateRule($0) }
        )
    }
}

private struct RuleEditorView: View {
    @Binding var rule: Rule

    var body: some View {
        Form {
            TextField("Название", text: $rule.title)
            Toggle("Включено", isOn: $rule.enabled)
            Stepper("Приоритет: \(rule.priority)", value: $rule.priority, in: 20...500)
            Picker("Результат", selection: $rule.effect) {
                Text("Разрешить").tag(RuleEffect.allow)
                Text("Блокировать").tag(RuleEffect.block)
                Text("Спросить").tag(RuleEffect.ask)
            }
            Picker(
                "Модуль",
                selection: Binding(
                    get: { rule.targetModules.first ?? "layout-engine" },
                    set: { rule.targetModules = [$0] }
                )
            ) {
                Text("Конвертация").tag("layout-engine")
                Text("Сниппеты").tag("snippet-engine")
            }
            Picker("Условие", selection: conditionType) {
                Text("Приложение").tag("app.bundleId")
                Text("Конкретный сниппет").tag("snippet.id")
                Text("Группа сниппетов").tag("snippet.groupId")
                Text("Тип действия").tag("action.kind")
            }
            TextField(
                conditionLabel,
                text: Binding(
                    get: { rule.conditions.first?.equals ?? "" },
                    set: {
                        rule.conditions = [
                            RuleCondition(type: "app.bundleId", equals: $0)
                        ]
                    }
                )
            )
            TextField("Объяснение", text: $rule.explanation)
        }
        .formStyle(.grouped)
        .padding(12)
    }

    private var conditionType: Binding<String> {
        Binding(
            get: { rule.conditions.first?.type ?? "app.bundleId" },
            set: { type in
                rule.conditions = [
                    RuleCondition(type: type, equals: "")
                ]
            }
        )
    }

    private var conditionLabel: String {
        switch rule.conditions.first?.type {
        case "snippet.id": "ID сниппета"
        case "snippet.groupId": "ID группы сниппетов"
        case "action.kind": "Тип действия"
        default: "Bundle ID приложения"
        }
    }
}

private struct ApplicationsSettingsView: View {
    @ObservedObject var runtimeCoordinator: RuntimeCoordinator
    @State private var selectedId: String?
    @State private var newBundleId = ""
    @State private var newDisplayName = ""

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Приложения")
                    .font(.largeTitle)
                Spacer()
            }
            .padding(20)
            Divider()
            HSplitView {
                VStack(spacing: 10) {
                    List(runtimeCoordinator.appProfiles, selection: $selectedId) { profile in
                        VStack(alignment: .leading) {
                            Text(profile.displayName)
                            Text(profile.bundleIdentifier)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .tag(profile.id)
                    }
                    VStack(spacing: 8) {
                        TextField("Название", text: $newDisplayName)
                        TextField("Bundle ID", text: $newBundleId)
                        Button("Добавить профиль") {
                            selectedId = runtimeCoordinator.createAppProfile(
                                bundleIdentifier: newBundleId,
                                displayName: newDisplayName
                            )
                            if selectedId != nil {
                                newBundleId = ""
                                newDisplayName = ""
                            }
                        }
                        .disabled(newBundleId.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                    .padding(12)
                }
                .frame(minWidth: 250)

                if let binding = selectedProfileBinding {
                    AppProfileEditorView(
                        profile: binding,
                        delete: {
                            runtimeCoordinator.deleteAppProfile(id: binding.wrappedValue.id)
                            selectedId = runtimeCoordinator.appProfiles.first?.id
                        }
                    )
                    .frame(minWidth: 430)
                } else {
                    ContentUnavailableView(
                        "Нет профиля",
                        systemImage: "app.badge",
                        description: Text("Добавьте Bundle ID приложения для отдельных правил.")
                    )
                    .frame(minWidth: 430)
                }
            }
        }
    }

    private var selectedProfileBinding: Binding<AppProfile>? {
        guard let selectedId,
              let profile = runtimeCoordinator.appProfiles.first(where: { $0.id == selectedId }) else {
            return nil
        }
        return Binding(
            get: {
                runtimeCoordinator.appProfiles.first(where: { $0.id == selectedId }) ?? profile
            },
            set: { runtimeCoordinator.updateAppProfile($0) }
        )
    }
}

private struct AppProfileEditorView: View {
    @Binding var profile: AppProfile
    let delete: () -> Void

    var body: some View {
        Form {
            TextField("Название", text: $profile.displayName)
            TextField("Bundle ID", text: $profile.bundleIdentifier)
            Toggle("Разрешить конвертацию", isOn: $profile.layoutConversionEnabled)
            Toggle("Разрешить сниппеты", isOn: $profile.snippetsEnabled)
            Button("Удалить профиль", role: .destructive, action: delete)
        }
        .formStyle(.grouped)
        .padding(12)
    }
}

private struct PasswordsSettingsView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Пароли")
                .font(.largeTitle)
            Label(
                "KeySwitch не хранит логины и пароли.",
                systemImage: "lock.shield"
            )
            Text("KeySwitch остаётся запущенным при блокировке сессии и возобновляет работу после разблокировки. Защищённый экран разблокировки macOS не передаёт приложению горячие клавиши и поле пароля.")
                .foregroundStyle(.secondary)
            Text("В защищенных полях конвертация и сниппеты блокируются. Автозаполнение и синхронизацию выполняет Apple Passwords без передачи секрета в KeySwitch или clipboard.")
                .foregroundStyle(.secondary)
            Button("Открыть Apple Passwords") {
                let candidates = [
                    "/System/Applications/Passwords.app",
                    "/Applications/Passwords.app"
                ]
                if let path = candidates.first(where: {
                    FileManager.default.fileExists(atPath: $0)
                }) {
                    NSWorkspace.shared.openApplication(
                        at: URL(fileURLWithPath: path),
                        configuration: NSWorkspace.OpenConfiguration()
                    )
                }
            }
            Spacer()
        }
        .padding(28)
    }
}

private struct SmokeSettingsView: View {
    @ObservedObject var runtimeCoordinator: RuntimeCoordinator

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Проверка")
                .font(.largeTitle)
            Text("Ручная проверка live-сценария в TextEdit или другом текстовом приложении.")
                .foregroundStyle(.secondary)

            Grid(alignment: .leading, horizontalSpacing: 18, verticalSpacing: 10) {
                GridRow {
                    Text("1")
                    Text("Откройте TextEdit smoke file через `scripts/keyswitch/prepare_textedit_smoke.sh`.")
                }
                GridRow {
                    Text("2")
                    Text("Включите монитор в разделе `Диагностика`.")
                }
                GridRow {
                    Text("3")
                    Text("В `Сочетания клавиш` включите живую обработку и проверьте назначенную горячую клавишу.")
                }
                GridRow {
                    Text("4")
                    Text("Введите `руддщ`, затем нажмите назначенную клавишу переключения.")
                }
                GridRow {
                    Text("5")
                    Text("Проверьте преобразование в `hello` и выполните Undo.")
                }
            }

            Divider()

            Grid(alignment: .leading, horizontalSpacing: 18, verticalSpacing: 10) {
                GridRow {
                    Text("Runtime")
                    Text(runtimeCoordinator.status.mode.rawValue)
                }
                GridRow {
                    Text("Monitor")
                    Text(runtimeCoordinator.hotkeyMonitor.isRunning ? "запущен" : "остановлен")
                }
                GridRow {
                    Text("Живой режим")
                    Text(runtimeCoordinator.liveTextOperationsEnabled ? "включён" : "выключен")
                }
                GridRow {
                    Text("Последний маршрут")
                    Text(runtimeCoordinator.lastHotkeyRouteResult?.decision.rawValue ?? "нет")
                }
                GridRow {
                    Text("Выполнение")
                    Text(runtimeCoordinator.lastTextExecutionResult?.summary ?? "нет")
                }
                GridRow {
                    Text("Undo")
                    Text(runtimeCoordinator.lastUndoRecord == nil ? "нет" : "доступно")
                }
            }

            Text("Автоматически live-тест не запускается, потому что он меняет текст в активном приложении.")
                .foregroundStyle(.secondary)
            Spacer()
        }
        .padding(28)
    }
}

private struct StatusMetric: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.headline)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 10)
                .padding(.horizontal, 12)
                .background(.background.secondary, in: RoundedRectangle(cornerRadius: 8))
        }
    }
}
