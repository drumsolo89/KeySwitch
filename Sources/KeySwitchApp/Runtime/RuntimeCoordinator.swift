import Foundation
import AppKit
import KeySwitchCore

@MainActor
final class RuntimeCoordinator: ObservableObject {
    @Published private(set) var status: RuntimeStatus
    @Published private(set) var hotkeyMonitor: GlobalHotkeyMonitor
    @Published var hotkeyRoutingSettings = HotkeyRoutingSettings()
    @Published var textExecutionMode: TextExecutionMode = .keyboardSimulation
    @Published var liveTextOperationsEnabled = true
    @Published private(set) var lastHotkeyRouteResult: HotkeyRouteResult?
    @Published private(set) var lastInputContext: InputContext?
    @Published private(set) var lastTextOperationPlan: TextOperationPlan?
    @Published private(set) var lastTextExecutionResult: TextExecutionResult?
    @Published private(set) var lastUndoRecord: UndoRecord?
    @Published private(set) var auditEvents: [AuditEvent] = []
    @Published private(set) var snippets: [Snippet] = []
    @Published private(set) var snippetGroups: [SnippetGroup] = []
    @Published private(set) var userRules: [Rule] = []
    @Published private(set) var appProfiles: [AppProfile] = []
    @Published private(set) var snippetRegistrationIssues: [String: String] = [:]
    @Published private(set) var registeredShortcutOwnerIds: [String] = []
    @Published private(set) var snippetStorageIssue: String?
    @Published private(set) var settingsTransferMessage: String?
    @Published private(set) var sessionActivity: UserSessionActivity = .active

    private let permissionChecker: PermissionChecker
    private let hotkeyActionRouter = HotkeyActionRouter()
    private let lastWordPlanner = LastWordConversionPlanner()
    private let caseTransformer = CaseTransformer()
    private let textOperationExecutor = TextOperationExecutor()
    private let selectionClipboardService = SelectionClipboardService()
    private let accessibilityTextService = AccessibilityTextService()
    private let inputSourceController = InputSourceController()
    private let activeAppContextProvider = ActiveAppContextProvider()
    private let diagnosticsReporter = RuntimeDiagnosticsReporter()
    private let shortcutRegistrar = GlobalShortcutRegistrar()
    private let userDefaults: UserDefaults
    private let snippetStore: SnippetStore
    private let snippetGroupStore: SnippetGroupStore
    private let ruleStore: RuleStore
    private let appProfileStore: AppProfileStore
    private let settingsArchiveService = SettingsArchiveService()
    private let sessionRuntimePolicy = SessionRuntimePolicy()
    private static let hotkeySettingsKey = "keyswitch.hotkeyRoutingSettings.v2"
    private static let launchAtLoginPreferenceKey = "keyswitch.launchAtLogin.enabled"
    private static let runtimeEnabledPreferenceKey = "keyswitch.runtime.enabled"
    private static let upperCaseShortcutOwner = "action.upperCase"
    private static let lowerCaseShortcutOwner = "action.lowerCase"
    private static let toggleCaseShortcutOwner = "action.toggleCase"
    private static let wordHotkeySettleDelayNanoseconds: UInt64 = 150_000_000
    private var lastUndoTarget: FocusedTextTarget?
    private var hotkeyRoutingTask: Task<Void, Never>?

    init(
        permissionChecker: PermissionChecker = PermissionChecker(),
        userDefaults: UserDefaults = .standard
    ) {
        self.permissionChecker = permissionChecker
        self.userDefaults = userDefaults
        self.snippetStore = SnippetStore(userDefaults: userDefaults)
        self.snippetGroupStore = SnippetGroupStore(userDefaults: userDefaults)
        self.ruleStore = RuleStore(userDefaults: userDefaults)
        self.appProfileStore = AppProfileStore(userDefaults: userDefaults)
        self.hotkeyMonitor = GlobalHotkeyMonitor()
        self.snippets = snippetStore.load()
        self.snippetGroups = snippetGroupStore.load()
        self.userRules = ruleStore.load()
        self.appProfiles = appProfileStore.load()
        if let data = userDefaults.data(forKey: Self.hotkeySettingsKey),
           let settings = try? JSONDecoder().decode(HotkeyRoutingSettings.self, from: data) {
            self.hotkeyRoutingSettings = settings
        }
        let permissions = permissionChecker.snapshot()
        let runtimeEnabled = userDefaults.object(
            forKey: Self.runtimeEnabledPreferenceKey
        ).map { _ in
            userDefaults.bool(forKey: Self.runtimeEnabledPreferenceKey)
        } ?? true
        self.status = RuntimeCoordinator.makeStatus(
            from: permissions,
            paused: !runtimeEnabled
        )
        self.hotkeyMonitor.setTriggerModifier(hotkeyRoutingSettings.triggerModifier)
        self.hotkeyMonitor.onDetection = { [weak self] detection in
            self?.scheduleHotkeyDetection(detection)
        }
        self.shortcutRegistrar.onShortcut = { [weak self] ownerId in
            guard let self else {
                return
            }
            self.hotkeyMonitor.suppressModifierTapForRegisteredShortcut()
            if ownerId == Self.upperCaseShortcutOwner {
                self.transformSelection(.upper)
            } else if ownerId == Self.lowerCaseShortcutOwner {
                self.transformSelection(.lower)
            } else if ownerId == Self.toggleCaseShortcutOwner {
                self.transformSelection(.toggle)
            } else {
                self.executeSnippet(id: ownerId)
            }
        }
        reconcileGlobalShortcuts()
        configureLaunchAtLoginIfNeeded()
        reconcileHotkeyMonitor()
        writeDiagnostics()
    }

    func refresh() {
        let permissions = permissionChecker.snapshot()
        status = Self.makeStatus(from: permissions, paused: status.mode == .paused)
        reconcileGlobalShortcuts()
        reconcileHotkeyMonitor()
        writeDiagnostics()
    }

    func userSessionDidResignActive() {
        guard sessionActivity != .inactive else {
            return
        }
        sessionActivity = .inactive
        hotkeyMonitor.resetWordBuffer()
        lastUndoRecord = nil
        lastUndoTarget = nil
        lastTextOperationPlan = nil
        lastTextExecutionResult = nil
        reconcileGlobalShortcuts()
        reconcileHotkeyMonitor()
        writeDiagnostics()
    }

    func userSessionDidBecomeActive() {
        sessionActivity = .active
        refresh()
    }

    var currentLayoutTitle: String {
        switch inputSourceController.currentLayout() {
        case .ru: "RU"
        case .en: "EN"
        default: "—"
        }
    }

    func pause() {
        userDefaults.set(false, forKey: Self.runtimeEnabledPreferenceKey)
        hotkeyMonitor.stop()
        _ = shortcutRegistrar.register([])
        status = RuntimeStatus(
            mode: .paused,
            summary: "KeySwitch поставлен на паузу.",
            permissions: status.permissions
        )
        writeDiagnostics()
    }

    func resume() {
        userDefaults.set(true, forKey: Self.runtimeEnabledPreferenceKey)
        status = Self.makeStatus(from: permissionChecker.snapshot(), paused: false)
        reconcileHotkeyMonitor()
        reconcileGlobalShortcuts()
        writeDiagnostics()
    }

    func startHotkeyMonitor() {
        reconcileHotkeyMonitor()
    }

    func stopHotkeyMonitor() {
        hotkeyMonitor.stop()
    }

    func setControlTapConversionEnabled(_ enabled: Bool) {
        hotkeyRoutingSettings.controlTapConvertsLastWord = enabled
        saveHotkeySettings()
    }

    func setTriggerModifier(_ modifier: ModifierKey) {
        hotkeyRoutingSettings.triggerModifier = modifier
        hotkeyMonitor.setTriggerModifier(modifier)
        saveHotkeySettings()
    }

    func setConvertSelectionEnabled(_ enabled: Bool) {
        hotkeyRoutingSettings.convertSelection = enabled
        saveHotkeySettings()
    }

    func setConvertCompletedWordEnabled(_ enabled: Bool) {
        hotkeyRoutingSettings.convertCompletedWord = enabled
        saveHotkeySettings()
    }

    func setSwitchLayoutAfterConversionEnabled(_ enabled: Bool) {
        hotkeyRoutingSettings.switchLayoutAfterConversion = enabled
        saveHotkeySettings()
    }

    func setToggleCaseHotkey(_ hotkey: HotkeyDescriptor?) {
        hotkeyRoutingSettings.toggleCaseHotkey = hotkey
        saveHotkeySettings()
        reconcileGlobalShortcuts()
    }

    func setUpperCaseHotkey(_ hotkey: HotkeyDescriptor?) {
        hotkeyRoutingSettings.upperCaseHotkey = hotkey
        saveHotkeySettings()
        reconcileGlobalShortcuts()
    }

    func setLowerCaseHotkey(_ hotkey: HotkeyDescriptor?) {
        hotkeyRoutingSettings.lowerCaseHotkey = hotkey
        saveHotkeySettings()
        reconcileGlobalShortcuts()
    }

    func setTextExecutionMode(_ mode: TextExecutionMode) {
        textExecutionMode = mode
    }

    func setLiveTextOperationsEnabled(_ enabled: Bool) {
        liveTextOperationsEnabled = enabled
    }

    func createSnippet(groupId: String? = nil) -> String {
        let id = UUID().uuidString
        var updated = snippets
        updated.append(
            Snippet(
                id: id,
                title: "Новый сниппет",
                groupId: groupId,
                body: "",
                hotkey: nil
            )
        )
        persistSnippets(updated)
        return id
    }

    @discardableResult
    func updateSnippet(_ snippet: Snippet) -> Bool {
        guard let index = snippets.firstIndex(where: { $0.id == snippet.id }) else {
            return false
        }
        var updated = snippets
        updated[index] = snippet
        return persistSnippets(updated)
    }

    func deleteSnippet(id: String) {
        let updated = snippets.filter { $0.id != id }
        persistSnippets(updated)
    }

    func createSnippetGroup() -> String {
        let id = UUID().uuidString
        snippetGroups.append(
            SnippetGroup(id: id, title: "Новая группа")
        )
        persistSnippetGroups()
        return id
    }

    func updateSnippetGroup(_ group: SnippetGroup) {
        guard let index = snippetGroups.firstIndex(where: { $0.id == group.id }) else {
            return
        }
        snippetGroups[index] = group
        persistSnippetGroups()
        reconcileGlobalShortcuts()
    }

    func deleteSnippetGroup(id: String) {
        let updatedSnippets = snippets.map { snippet in
            guard snippet.groupId == id else { return snippet }
            var updated = snippet
            updated.groupId = nil
            return updated
        }
        guard persistSnippets(updatedSnippets) else {
            return
        }
        snippetGroups.removeAll { $0.id == id }
        persistSnippetGroups()
    }

    func createRule() -> String {
        let id = UUID().uuidString
        userRules.append(
            Rule(
                id: id,
                title: "Новое правило",
                priority: 150,
                scope: .app,
                effect: .block,
                targetModules: ["layout-engine"],
                conditions: [
                    RuleCondition(type: "app.bundleId", equals: "")
                ],
                explanation: "Действие заблокировано пользовательским правилом."
            )
        )
        persistRules()
        return id
    }

    func updateRule(_ rule: Rule) {
        guard let index = userRules.firstIndex(where: { $0.id == rule.id }) else {
            return
        }
        userRules[index] = rule
        persistRules()
    }

    func deleteRule(id: String) {
        userRules.removeAll { $0.id == id }
        persistRules()
    }

    func createAppProfile(
        bundleIdentifier: String,
        displayName: String
    ) -> String? {
        let normalizedBundleIdentifier = bundleIdentifier
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalizedBundleIdentifier.isEmpty,
              !appProfiles.contains(where: {
                  $0.bundleIdentifier == normalizedBundleIdentifier
              }) else {
            return nil
        }
        let id = UUID().uuidString
        appProfiles.append(
            AppProfile(
                id: id,
                bundleIdentifier: normalizedBundleIdentifier,
                displayName: displayName.isEmpty
                    ? normalizedBundleIdentifier
                    : displayName
            )
        )
        persistAppProfiles()
        return id
    }

    func updateAppProfile(_ profile: AppProfile) {
        guard let index = appProfiles.firstIndex(where: { $0.id == profile.id }) else {
            return
        }
        appProfiles[index] = profile
        persistAppProfiles()
    }

    func deleteAppProfile(id: String) {
        appProfiles.removeAll { $0.id == id }
        persistAppProfiles()
    }

    func exportSettings(to url: URL) throws {
        let archive = settingsArchiveService.makeArchive(
            hotkeySettings: hotkeyRoutingSettings,
            snippets: snippets,
            snippetGroups: snippetGroups,
            rules: userRules,
            appProfiles: appProfiles
        )
        try settingsArchiveService.write(archive, to: url)
        settingsTransferMessage = "Настройки экспортированы без чувствительных сниппетов."
    }

    func previewImport(from url: URL) throws -> SettingsArchive {
        try settingsArchiveService.read(from: url)
    }

    @discardableResult
    func applyImport(_ archive: SettingsArchive) -> Bool {
        let safeArchive = archive.safeForImport
        let sensitiveSnippets = snippets.filter(\.sensitive)
        let validGroupIds = Set(safeArchive.snippetGroups.map(\.id))
        let importedSnippets = safeArchive.snippets.map { snippet in
            var copy = snippet
            if let groupId = copy.groupId, !validGroupIds.contains(groupId) {
                copy.groupId = nil
            }
            return copy
        }
        let mergedSnippets = importedSnippets + sensitiveSnippets
        guard snippetStore.save(mergedSnippets) else {
            settingsTransferMessage = "Импорт остановлен: не удалось сохранить Keychain."
            return false
        }

        snippets = mergedSnippets
        snippetGroups = safeArchive.snippetGroups
        userRules = safeArchive.rules
        appProfiles = safeArchive.appProfiles
        hotkeyRoutingSettings = safeArchive.hotkeySettings
        snippetGroupStore.save(snippetGroups)
        ruleStore.save(userRules)
        appProfileStore.save(appProfiles)
        saveHotkeySettings()
        hotkeyMonitor.setTriggerModifier(hotkeyRoutingSettings.triggerModifier)
        reconcileGlobalShortcuts()
        settingsTransferMessage = "Импорт применён. Чувствительные сниппеты сохранены локально."
        writeDiagnostics()
        return true
    }

    func transformSelection(_ transformation: CaseTransformation) {
        guard status.mode == .ready else {
            return
        }
        let context = activeAppContextProvider.currentContext()
        lastInputContext = context
        guard !context.secureInputActive,
              let target = accessibilityTextService.focusedTarget(),
              target.resolved.kind == .replaceSelection else {
            lastTextExecutionResult = TextExecutionResult(
                executed: false,
                summary: "Case transformation requires selected non-secure text.",
                undoRecord: nil
            )
            writeDiagnostics()
            return
        }

        let transformed = caseTransformer.transform(
            target.resolved.text,
            using: transformation
        )
        let plan = TextOperationPlan(
            kind: .replaceSelection,
            deleteCharacterCount: target.resolved.text.count,
            insertText: transformed,
            undoRecord: UndoRecord(
                operationKind: .replaceSelection,
                deletedCharacterCount: transformed.count,
                insertedCharacterCount: target.resolved.text.count,
                restoreText: target.resolved.text
            ),
            safeSummary: "Transform selected text: \(transformation.rawValue)."
        )
        let execution = textOperationExecutor.execute(
            plan,
            target: target,
            targetProcessIdentifier: NSWorkspace.shared.frontmostApplication?.processIdentifier,
            mode: textExecutionMode,
            liveTextOperationsEnabled: liveTextOperationsEnabled
        )
        lastTextOperationPlan = plan
        lastTextExecutionResult = execution
        lastUndoRecord = execution.undoRecord
        lastUndoTarget = execution.executed
            ? accessibilityTextService.targetAfterReplacement(
                target,
                replacement: transformed
            )
            : nil
        if execution.executed {
            hotkeyMonitor.resetWordBuffer()
        }
        writeDiagnostics()
    }

    func undoLastTextOperation() {
        guard let lastUndoRecord else {
            lastTextExecutionResult = TextExecutionResult(
                executed: false,
                summary: "Undo skipped: no undo record.",
                undoRecord: nil
            )
            return
        }

        let targetProcessIdentifier = NSWorkspace.shared.frontmostApplication?.processIdentifier
        let result: TextExecutionResult
        if lastUndoTarget == nil,
           let lastTextOperationPlan,
           textExecutionMode == .keyboardSimulation,
           liveTextOperationsEnabled {
            let verifiedUndoPlan = TextOperationPlan(
                kind: lastUndoRecord.operationKind,
                deleteCharacterCount: lastUndoRecord.deletedCharacterCount,
                insertText: lastUndoRecord.restoreText,
                undoRecord: UndoRecord(
                    operationKind: lastUndoRecord.operationKind,
                    deletedCharacterCount: lastUndoRecord.insertedCharacterCount,
                    insertedCharacterCount: lastUndoRecord.deletedCharacterCount,
                    restoreText: lastTextOperationPlan.insertText
                ),
                safeSummary: "Verified undo: restore \(lastUndoRecord.restoreText.count) chars."
            )
            result = selectionClipboardService.replacePreviousText(
                using: verifiedUndoPlan,
                targetProcessIdentifier: targetProcessIdentifier
            )
        } else {
            result = textOperationExecutor.executeUndo(
                lastUndoRecord,
                target: lastUndoTarget,
                targetProcessIdentifier: targetProcessIdentifier,
                mode: textExecutionMode,
                liveTextOperationsEnabled: liveTextOperationsEnabled
            )
        }
        lastTextExecutionResult = result
        if result.executed {
            self.lastUndoRecord = nil
            self.lastUndoTarget = nil
            self.lastTextOperationPlan = nil
            hotkeyMonitor.resetWordBuffer()
        }
        auditEvents.append(
            AuditEvent(
                id: "aud_layout_undo",
                eventKind: result.executed ? .undoExecuted : .actionRequested,
                actionId: "act_layout_convert_last_word",
                triggerId: "manual_undo",
                appBundleId: lastInputContext?.activeBundleId,
                module: "layout-engine",
                safeSummary: result.summary
            )
        )
        trimAuditEvents()
        writeDiagnostics()
    }

    func openSettings(for kind: PermissionKind) {
        switch kind {
        case .accessibility:
            permissionChecker.openAccessibilitySettings()
        case .inputMonitoring:
            permissionChecker.openInputMonitoringSettings()
        case .launchAtLogin:
            permissionChecker.openLoginItemsSettings()
        }
    }

    func setLaunchAtLoginEnabled(_ enabled: Bool) {
        userDefaults.set(enabled, forKey: Self.launchAtLoginPreferenceKey)
        _ = permissionChecker.setLaunchAtLoginEnabled(enabled)
        refresh()
    }

    func requestAccessibilityAccess() {
        _ = permissionChecker.requestAccessibilityAccess()
        refresh()
    }

    func requestInputMonitoringAccess() {
        _ = permissionChecker.requestInputMonitoringAccess()
        refresh()
    }

    func requestMissingRuntimePermissions() {
        let permissions = permissionChecker.snapshot()
        if permissions.accessibility.state != .granted {
            _ = permissionChecker.requestAccessibilityAccess()
        }
        if permissions.inputMonitoring.state != .granted {
            _ = permissionChecker.requestInputMonitoringAccess()
        }
        refresh()
    }

    private static func makeStatus(from permissions: PermissionSnapshot, paused: Bool) -> RuntimeStatus {
        if paused {
            return RuntimeStatus(mode: .paused, summary: "KeySwitch поставлен на паузу.", permissions: permissions)
        }

        if permissions.hasRuntimeMinimum {
            return RuntimeStatus(mode: .ready, summary: "Runtime готов к подключению Input Monitor.", permissions: permissions)
        }

        return RuntimeStatus(
            mode: .degraded,
            summary: "Runtime работает в ограниченном режиме: нужны разрешения macOS.",
            permissions: permissions
        )
    }

    private func routeHotkeyDetection(_ detection: HotkeyDetection) {
        let context = activeAppContextProvider.currentContext()
        lastInputContext = context
        let result = hotkeyActionRouter.route(
            detection: detection,
            settings: hotkeyRoutingSettings,
            runtimeStatus: status,
            context: context,
            rules: effectiveRules()
        )
        lastHotkeyRouteResult = result
        auditEvents.append(contentsOf: result.auditEvents)
        execute(result)
        trimAuditEvents()
        writeDiagnostics()
    }

    private func scheduleHotkeyDetection(_ detection: HotkeyDetection) {
        hotkeyRoutingTask?.cancel()
        let shouldSettleWord = activeAppContextProvider.currentContext().activeBundleId
            == "com.microsoft.Word"
        let delay = shouldSettleWord
            ? Self.wordHotkeySettleDelayNanoseconds
            : 0
        hotkeyRoutingTask = Task { @MainActor [weak self] in
            if delay > 0 {
                try? await Task.sleep(nanoseconds: delay)
            }
            guard !Task.isCancelled else {
                return
            }
            self?.routeHotkeyDetection(detection)
        }
    }

    private func execute(_ routeResult: HotkeyRouteResult) {
        guard routeResult.decision == .routed, routeResult.action?.kind == .convertLastWord else {
            return
        }
        if routeResult.requiresConfirmation,
           !confirmAction(
               title: routeResult.action?.title ?? "Выполнить действие?",
               reason: routeResult.reason
           ) {
            lastTextExecutionResult = TextExecutionResult(
                executed: false,
                summary: "Операция отменена пользователем.",
                undoRecord: nil
            )
            return
        }

        do {
            let targetProcessIdentifier = NSWorkspace.shared.frontmostApplication?.processIdentifier
            let activeBundleIdentifier = NSWorkspace.shared.frontmostApplication?.bundleIdentifier
            let focusedTarget = accessibilityTextService.focusedTarget()
            let clipboardSelection: ClipboardSelectionCapture?
            let capturedPreviousWord: Bool
            if focusedTarget == nil,
               activeBundleIdentifier == "com.microsoft.Word",
               textExecutionMode == .keyboardSimulation,
               liveTextOperationsEnabled {
                let existingSelection = selectionClipboardService.captureSelectedText(
                    targetProcessIdentifier: targetProcessIdentifier
                )
                if let existingSelection {
                    clipboardSelection = existingSelection
                    capturedPreviousWord = false
                } else {
                    clipboardSelection = selectionClipboardService.capturePreviousWord(
                        targetProcessIdentifier: targetProcessIdentifier
                    )
                    capturedPreviousWord = clipboardSelection != nil
                }
            } else {
                capturedPreviousWord = false
                if focusedTarget == nil,
                   hotkeyRoutingSettings.convertSelection,
                   textExecutionMode == .keyboardSimulation,
                   liveTextOperationsEnabled,
                   accessibilityTextService.focusedElementSupportsSelectionCapture() {
                    clipboardSelection = selectionClipboardService.captureSelectedText(
                        targetProcessIdentifier: targetProcessIdentifier
                    )
                } else {
                    clipboardSelection = nil
                }
            }
            if focusedTarget?.resolved.kind == .replaceSelection,
               !hotkeyRoutingSettings.convertSelection {
                throw LayoutExecutionError.selectionConversionDisabled
            }
            if focusedTarget?.resolved.kind == .replaceCompletedWord,
               !hotkeyRoutingSettings.convertCompletedWord {
                throw LayoutExecutionError.completedWordConversionDisabled
            }

            let plan: TextOperationPlan
            let requiresVerifiedKeyboardReplacement: Bool
            if let clipboardSelection {
                if capturedPreviousWord {
                    plan = try lastWordPlanner.planLastWord(
                        from: WordBufferSnapshot(currentWord: clipboardSelection.text)
                    )
                } else {
                    plan = try lastWordPlanner.planText(
                        clipboardSelection.text,
                        kind: .replaceSelection
                    )
                }
                requiresVerifiedKeyboardReplacement = false
            } else if let focusedTarget {
                plan = try lastWordPlanner.planText(
                    focusedTarget.resolved.text,
                    kind: focusedTarget.resolved.kind
                )
                requiresVerifiedKeyboardReplacement = false
            } else if !hotkeyMonitor.wordBufferSnapshot.currentWord.isEmpty {
                plan = try lastWordPlanner.planLastWord(from: hotkeyMonitor.wordBufferSnapshot)
                requiresVerifiedKeyboardReplacement = true
            } else if hotkeyRoutingSettings.convertCompletedWord {
                plan = try lastWordPlanner.planCompletedWord(from: hotkeyMonitor.wordBufferSnapshot)
                requiresVerifiedKeyboardReplacement = true
            } else {
                throw LayoutExecutionError.noConvertibleText
            }

            let execution: TextExecutionResult
            if let clipboardSelection {
                execution = selectionClipboardService.replaceSelection(
                    clipboardSelection,
                    using: plan,
                    targetProcessIdentifier: targetProcessIdentifier
                )
            } else if requiresVerifiedKeyboardReplacement {
                execution = selectionClipboardService.replacePreviousText(
                    using: plan,
                    targetProcessIdentifier: targetProcessIdentifier
                )
            } else {
                execution = textOperationExecutor.execute(
                    plan,
                    target: focusedTarget,
                    targetProcessIdentifier: targetProcessIdentifier,
                    mode: textExecutionMode,
                    liveTextOperationsEnabled: liveTextOperationsEnabled
                )
            }
            lastTextOperationPlan = plan
            lastTextExecutionResult = execution
            lastUndoRecord = execution.undoRecord
            lastUndoTarget = execution.executed
                ? focusedTarget.map {
                    accessibilityTextService.targetAfterReplacement(
                        $0,
                        replacement: plan.insertText
                    )
                }
                : nil
            if execution.executed {
                switch plan.kind {
                case .replaceLastWord:
                    hotkeyMonitor.replaceCurrentWord(with: plan.insertText)
                case .replaceCompletedWord:
                    hotkeyMonitor.replaceCompletedWord(with: plan.insertText)
                case .replaceSelection:
                    hotkeyMonitor.resetWordBuffer()
                }
                if hotkeyRoutingSettings.switchLayoutAfterConversion,
                   let targetLayout = plan.targetLayout {
                    _ = inputSourceController.select(targetLayout)
                }
            }
            auditEvents.append(
                AuditEvent(
                    id: "aud_layout_operation_planned",
                    eventKind: execution.executed ? .actionExecuted : .actionRequested,
                    actionId: routeResult.action?.id,
                    triggerId: "trg_ctrl_tap_convert_last_word",
                    appBundleId: lastInputContext?.activeBundleId,
                    module: "layout-engine",
                    safeSummary: execution.summary
                )
            )
        } catch {
            lastTextExecutionResult = TextExecutionResult(
                executed: false,
                summary: "Layout operation skipped: \(error)",
                undoRecord: nil
            )
            auditEvents.append(
                AuditEvent(
                    id: "aud_layout_operation_failed",
                    eventKind: .actionFailed,
                    actionId: routeResult.action?.id,
                    triggerId: "trg_ctrl_tap_convert_last_word",
                    appBundleId: lastInputContext?.activeBundleId,
                    module: "layout-engine",
                    safeSummary: "Layout operation skipped: \(error)"
                )
            )
        }
    }

    private func executeSnippet(id: String) {
        guard status.mode == .ready,
              let snippet = snippets.first(where: { $0.id == id }),
              snippet.enabled,
              isSnippetGroupEnabled(snippet.groupId),
              !snippet.body.isEmpty else {
            return
        }

        let context = activeAppContextProvider.currentContext()
        lastInputContext = context
        let action = KeySwitchAction(
            id: "act_snippet_insert_\(snippet.id)",
            kind: .insertSnippet,
            title: "Вставить сниппет",
            module: "snippet-engine",
            safetyLevel: snippet.sensitive ? .sensitive : .normal,
            undoable: false,
            resourceId: snippet.id,
            resourceGroupId: snippet.groupId
        )
        let evaluation = RuleEngine().evaluate(
            action: action,
            context: context,
            rules: effectiveRules() + [SystemRules.terminalDisablesSnippets]
        )
        if evaluation.decision == .ask,
           !confirmAction(title: "Вставить «\(snippet.title)»?", reason: evaluation.reason) {
            lastTextExecutionResult = TextExecutionResult(
                executed: false,
                summary: "Вставка сниппета отменена пользователем.",
                undoRecord: nil
            )
            writeDiagnostics()
            return
        }
        guard evaluation.decision != .blocked else {
            lastTextExecutionResult = TextExecutionResult(
                executed: false,
                summary: "Snippet blocked: \(evaluation.reason)",
                undoRecord: nil
            )
            auditEvents.append(
                AuditEvent(
                    id: "aud_snippet_blocked_\(UUID().uuidString)",
                    eventKind: .actionBlocked,
                    actionId: action.id,
                    triggerId: "snippet.hotkey",
                    ruleId: evaluation.matchedRuleId,
                    appBundleId: context.activeBundleId,
                    module: "snippet-engine",
                    safeSummary: evaluation.reason
                )
            )
            trimAuditEvents()
            writeDiagnostics()
            return
        }

        let result = textOperationExecutor.insertText(
            snippet.body,
            insertionMode: snippet.insertionMode,
            targetProcessIdentifier: NSWorkspace.shared.frontmostApplication?.processIdentifier,
            mode: textExecutionMode,
            liveTextOperationsEnabled: liveTextOperationsEnabled
        )
        lastTextExecutionResult = result
        if result.executed {
            hotkeyMonitor.resetWordBuffer()
            hotkeyMonitor.suppressModifierTapForRegisteredShortcut()
        }
        auditEvents.append(
            AuditEvent(
                id: "aud_snippet_\(UUID().uuidString)",
                eventKind: result.executed ? .actionExecuted : .actionFailed,
                actionId: action.id,
                triggerId: "snippet.hotkey",
                appBundleId: context.activeBundleId,
                module: "snippet-engine",
                safeSummary: result.executed
                    ? "Snippet inserted: \(snippet.title)."
                    : result.summary
            )
        )
        trimAuditEvents()
        writeDiagnostics()
    }

    private func trimAuditEvents() {
        if auditEvents.count > 50 {
            auditEvents.removeFirst(auditEvents.count - 50)
        }
    }

    private func confirmAction(title: String, reason: String) -> Bool {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = title
        alert.informativeText = reason
        alert.addButton(withTitle: "Продолжить")
        alert.addButton(withTitle: "Отмена")
        return alert.runModal() == .alertFirstButtonReturn
    }

    private func reconcileHotkeyMonitor() {
        if sessionRuntimePolicy.acceptsGlobalInput(
            runtimeMode: status.mode,
            sessionActivity: sessionActivity
        ) {
            hotkeyMonitor.start()
        } else {
            hotkeyMonitor.stop()
        }
    }

    private func writeDiagnostics() {
        diagnosticsReporter.write(
            status: status,
            sessionActivity: sessionActivity,
            monitorRunning: hotkeyMonitor.isRunning,
            executionMode: textExecutionMode,
            liveTextOperationsEnabled: liveTextOperationsEnabled,
            hotkeySettings: hotkeyRoutingSettings,
            snippetCount: snippets.count,
            registeredShortcutCount: registeredShortcutOwnerIds.count,
            shortcutIssueCount: snippetRegistrationIssues.count,
            lastRouteResult: lastHotkeyRouteResult,
            lastExecutionResult: lastTextExecutionResult,
            inputContext: lastInputContext
        )
    }

    private func saveHotkeySettings() {
        guard let data = try? JSONEncoder().encode(hotkeyRoutingSettings) else {
            return
        }
        userDefaults.set(data, forKey: Self.hotkeySettingsKey)
    }

    @discardableResult
    private func persistSnippets(_ updated: [Snippet]) -> Bool {
        guard snippetStore.save(updated) else {
            snippetStorageIssue = "Не удалось сохранить чувствительный текст в Связке ключей."
            return false
        }
        snippetStorageIssue = nil
        snippets = updated
        reconcileGlobalShortcuts()
        return true
    }

    private func persistRules() {
        ruleStore.save(userRules)
    }

    private func persistSnippetGroups() {
        snippetGroupStore.save(snippetGroups)
    }

    private func persistAppProfiles() {
        appProfileStore.save(appProfiles)
    }

    private func reconcileGlobalShortcuts() {
        guard sessionRuntimePolicy.acceptsGlobalInput(
            runtimeMode: status.mode,
            sessionActivity: sessionActivity
        ) else {
            _ = shortcutRegistrar.register([])
            registeredShortcutOwnerIds = []
            snippetRegistrationIssues = [:]
            return
        }
        var descriptors = snippets.compactMap { snippet
            -> (ownerId: String, descriptor: HotkeyDescriptor)? in
            guard snippet.enabled,
                  isSnippetGroupEnabled(snippet.groupId),
                  let hotkey = snippet.hotkey,
                  !hotkey.key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                return nil
            }
            return (snippet.id, hotkey)
        }
        let caseShortcuts: [(String, HotkeyDescriptor?)] = [
            (Self.upperCaseShortcutOwner, hotkeyRoutingSettings.upperCaseHotkey),
            (Self.lowerCaseShortcutOwner, hotkeyRoutingSettings.lowerCaseHotkey),
            (Self.toggleCaseShortcutOwner, hotkeyRoutingSettings.toggleCaseHotkey)
        ]
        for (ownerId, hotkey) in caseShortcuts {
            if let hotkey {
                descriptors.append((ownerId, hotkey))
            }
        }
        let conflicts = HotkeyConflictDetector().conflicts(in: descriptors)
        var issues: [String: String] = [:]
        for conflict in conflicts {
            let message = "Комбинация уже назначена другому действию."
            issues[conflict.firstOwnerId] = message
            issues[conflict.secondOwnerId] = message
        }
        let conflictedIds = Set(issues.keys)
        let registrationFailures = shortcutRegistrar.register(
            descriptors.filter { !conflictedIds.contains($0.ownerId) }
        )
        for ownerId in registrationFailures {
            issues[ownerId] = "Комбинация недоступна или занята другой программой."
        }
        snippetRegistrationIssues = issues
        registeredShortcutOwnerIds = shortcutRegistrar.registeredOwnerIds
    }

    private func effectiveRules() -> [Rule] {
        [SystemRules.secureInputBlocksText]
            + userRules
            + appProfiles.flatMap { $0.rules() }
    }

    private func isSnippetGroupEnabled(_ groupId: String?) -> Bool {
        guard let groupId else { return true }
        return snippetGroups.first(where: { $0.id == groupId })?.enabled ?? true
    }

    private func configureLaunchAtLoginIfNeeded() {
        guard Bundle.main.bundlePath.hasSuffix(".app") else {
            return
        }
        let hasPreference = userDefaults.object(
            forKey: Self.launchAtLoginPreferenceKey
        ) != nil
        let shouldEnable = hasPreference
            ? userDefaults.bool(forKey: Self.launchAtLoginPreferenceKey)
            : true
        if !hasPreference {
            userDefaults.set(true, forKey: Self.launchAtLoginPreferenceKey)
        }
        _ = permissionChecker.setLaunchAtLoginEnabled(shouldEnable)
    }
}

private enum LayoutExecutionError: LocalizedError {
    case selectionConversionDisabled
    case completedWordConversionDisabled
    case noConvertibleText

    var errorDescription: String? {
        switch self {
        case .selectionConversionDisabled:
            "Конвертация выделенного текста выключена."
        case .completedWordConversionDisabled:
            "Конвертация слова после пробела выключена."
        case .noConvertibleText:
            "Не найден текст для конвертации."
        }
    }
}
