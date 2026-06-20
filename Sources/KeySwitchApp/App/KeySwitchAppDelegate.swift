import AppKit
import Carbon
import SwiftUI
import KeySwitchCore

@MainActor
final class KeySwitchAppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem?
    private var settingsWindow: NSWindow?
    private var pauseMenuItem: NSMenuItem?
    private var undoMenuItem: NSMenuItem?
    private let instanceLock: ApplicationInstanceLock
    private let runtimeCoordinator: RuntimeCoordinator
    private let updateService: UpdateService

    init(instanceLock: ApplicationInstanceLock) {
        self.instanceLock = instanceLock
        self.runtimeCoordinator = RuntimeCoordinator()
        self.updateService = UpdateService()
        super.init()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        DistributedNotificationCenter.default().addObserver(
            self,
            selector: #selector(inputSourceChanged),
            name: Notification.Name(
                kTISNotifySelectedKeyboardInputSourceChanged as String
            ),
            object: nil
        )
        let workspaceNotifications = NSWorkspace.shared.notificationCenter
        workspaceNotifications.addObserver(
            self,
            selector: #selector(userSessionDidBecomeActive),
            name: NSWorkspace.sessionDidBecomeActiveNotification,
            object: nil
        )
        workspaceNotifications.addObserver(
            self,
            selector: #selector(userSessionDidResignActive),
            name: NSWorkspace.sessionDidResignActiveNotification,
            object: nil
        )
        configureMenuBar()
        if ApplicationInstaller().offerInstallationIfNeeded() {
            return
        }
        updateService.startAutomaticChecks()
        if !runtimeCoordinator.status.permissions.hasRuntimeMinimum {
            DispatchQueue.main.async { [weak self] in
                self?.openSettings()
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            guard let self,
                  !self.runtimeCoordinator.status.permissions.hasRuntimeMinimum else {
                return
            }
            self.runtimeCoordinator.requestMissingRuntimePermissions()
        }
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        runtimeCoordinator.refresh()
    }

    func applicationWillTerminate(_ notification: Notification) {
        DistributedNotificationCenter.default().removeObserver(self)
        NSWorkspace.shared.notificationCenter.removeObserver(self)
    }

    private func configureMenuBar() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.title = "KeySwitch"

        let menu = NSMenu()
        menu.delegate = self
        menu.addItem(NSMenuItem(title: "Открыть настройки", action: #selector(openSettings), keyEquivalent: ","))
        menu.addItem(NSMenuItem.separator())
        let pauseItem = NSMenuItem(
            title: "Пауза KeySwitch",
            action: #selector(togglePause),
            keyEquivalent: "p"
        )
        menu.addItem(pauseItem)
        pauseMenuItem = pauseItem
        let undoItem = NSMenuItem(
            title: "Отменить последнюю операцию",
            action: #selector(undoLastOperation),
            keyEquivalent: "z"
        )
        menu.addItem(undoItem)
        undoMenuItem = undoItem
        menu.addItem(NSMenuItem.separator())
        menu.addItem(NSMenuItem(title: "Выход", action: #selector(quit), keyEquivalent: "q"))
        item.menu = menu

        statusItem = item
        refreshMenuState()
    }

    @objc private func openSettings() {
        if settingsWindow == nil {
            let view = SettingsRootView(
                runtimeCoordinator: runtimeCoordinator,
                updateService: updateService
            )
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 960, height: 640),
                styleMask: [.titled, .closable, .miniaturizable, .resizable],
                backing: .buffered,
                defer: false
            )
            window.center()
            window.title = "KeySwitch"
            window.contentView = NSHostingView(rootView: view)
            settingsWindow = window
        }

        settingsWindow?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc private func togglePause() {
        if runtimeCoordinator.status.mode == .paused {
            runtimeCoordinator.resume()
        } else {
            runtimeCoordinator.pause()
        }
        refreshMenuState()
    }

    @objc private func undoLastOperation() {
        runtimeCoordinator.undoLastTextOperation()
        refreshMenuState()
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }

    @objc private func inputSourceChanged() {
        refreshMenuState()
    }

    @objc private func userSessionDidBecomeActive(_ notification: Notification) {
        runtimeCoordinator.userSessionDidBecomeActive()
        refreshMenuState()
    }

    @objc private func userSessionDidResignActive(_ notification: Notification) {
        runtimeCoordinator.userSessionDidResignActive()
        refreshMenuState()
    }

    func menuWillOpen(_ menu: NSMenu) {
        refreshMenuState()
    }

    private func refreshMenuState() {
        let paused = runtimeCoordinator.status.mode == .paused
        pauseMenuItem?.title = paused ? "Включить KeySwitch" : "Пауза KeySwitch"
        undoMenuItem?.isEnabled = runtimeCoordinator.lastUndoRecord != nil
        let layout = runtimeCoordinator.currentLayoutTitle
        statusItem?.button?.title = paused
            ? "KeySwitch · \(layout) · Пауза"
            : "KeySwitch · \(layout)"
    }
}
