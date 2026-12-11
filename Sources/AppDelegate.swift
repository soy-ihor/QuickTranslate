import AppKit
import ServiceManagement

final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private var statusItem: NSStatusItem!
    private var panel: NSPanel?
    private var lastPanelClose = Date.distantPast
    private let hotKey = HotKey()
    private var shortcut = Shortcut.load()
    private var hotKeyRegistered = false
    private var recorder: ShortcutRecorder?

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: "translate", accessibilityDescription: "QuickTranslate")
            button.target = self
            button.action = #selector(statusItemClicked)
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
        hotKey.onPress = { [weak self] in self?.togglePanel() }
        hotKeyRegistered = hotKey.register(shortcut)
        updateToolTip()
    }

    private func updateToolTip() {
        statusItem.button?.toolTip = "QuickTranslate (\(shortcut.displayString))"
    }

    @objc private func statusItemClicked(_ sender: NSStatusBarButton) {
        guard let event = NSApp.currentEvent else { return }
        if event.type == .rightMouseUp || event.modifierFlags.contains(.control) {
            closePanel()
            statusItem.menu = buildMenu()
            statusItem.button?.performClick(nil)
            statusItem.menu = nil
        } else if Date().timeIntervalSince(lastPanelClose) > 0.3 {
            togglePanel()
        }
    }

    private func togglePanel() {
        if panel != nil {
            closePanel()
            return
        }
        let controller = TranslatorViewController()
        controller.onClose = { [weak self] in self?.closePanel() }
        controller.onResize = { [weak self] size in self?.placePanel(size: size) }
        let panel = TranslatorPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .statusBar
        panel.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        panel.isReleasedWhenClosed = false
        panel.hidesOnDeactivate = false
        panel.becomesKeyOnlyIfNeeded = false
        panel.delegate = self
        panel.contentViewController = controller
        self.panel = panel
        placePanel(size: controller.view.fittingSize)
        panel.makeKeyAndOrderFront(nil)
    }

    private func placePanel(size: NSSize) {
        guard let panel, let anchor = statusItem.button?.window?.frame,
              let screen = statusItem.button?.window?.screen ?? NSScreen.main else { return }
        let visible = screen.visibleFrame
        let x = min(max(anchor.midX - size.width / 2, visible.minX + 8), visible.maxX - size.width - 8)
        let top = anchor.minY - 6
        panel.setFrame(NSRect(x: x, y: top - size.height, width: size.width, height: size.height), display: true)
    }

    private func closePanel() {
        guard let panel else { return }
        self.panel = nil
        lastPanelClose = Date()
        panel.close()
    }

    func windowDidResignKey(_ notification: Notification) {
        closePanel()
    }

    private func buildMenu() -> NSMenu {
        let menu = NSMenu()
        menu.addItem(item("Open Translator", #selector(openTranslator)))
        menu.addItem(.separator())

        let shortcutInfo = NSMenuItem(title: "Shortcut: \(shortcut.displayString)", action: nil, keyEquivalent: "")
        shortcutInfo.isEnabled = false
        menu.addItem(shortcutInfo)
        if !hotKeyRegistered {
            let warning = NSMenuItem(title: "Shortcut is taken by another app", action: nil, keyEquivalent: "")
            warning.isEnabled = false
            menu.addItem(warning)
        }
        menu.addItem(item("Change Shortcut…", #selector(changeShortcut)))
        menu.addItem(item("Download More Languages…", #selector(openLanguageSettings)))
        menu.addItem(.separator())

        let closeOnCopy = item("Close After Copying", #selector(toggleCloseOnCopy))
        closeOnCopy.state = Settings.closeOnCopy ? .on : .off
        menu.addItem(closeOnCopy)
        let login = item("Launch at Login", #selector(toggleLaunchAtLogin))
        login.state = SMAppService.mainApp.status == .enabled ? .on : .off
        menu.addItem(login)
        menu.addItem(.separator())

        menu.addItem(item("Quit QuickTranslate", #selector(NSApplication.terminate(_:)), key: "q", target: NSApp))
        return menu
    }

    private func item(_ title: String, _ action: Selector, key: String = "", target: AnyObject? = nil) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = target ?? self
        return item
    }

    @objc private func openTranslator() {
        togglePanel()
    }

    @objc private func openLanguageSettings() {
        Languages.openSettings()
    }

    @objc private func changeShortcut() {
        guard recorder == nil else { return }
        hotKey.unregister()
        let recorder = ShortcutRecorder(current: shortcut, onRecord: { [weak self] candidate in
            guard let self else { return nil }
            guard self.hotKey.register(candidate) else {
                return "\(candidate.displayString) is taken by another app. Try another."
            }
            self.shortcut = candidate
            self.shortcut.save()
            self.hotKeyRegistered = true
            self.updateToolTip()
            return nil
        }, onClose: { [weak self] in
            guard let self else { return }
            self.hotKeyRegistered = self.hotKey.register(self.shortcut)
            self.recorder = nil
        })
        self.recorder = recorder
        recorder.show()
    }

    @objc private func toggleCloseOnCopy() {
        Settings.closeOnCopy.toggle()
    }

    @objc private func toggleLaunchAtLogin() {
        let service = SMAppService.mainApp
        do {
            if service.status == .enabled {
                try service.unregister()
            } else {
                try service.register()
            }
        } catch {
            let alert = NSAlert()
            alert.messageText = "Could not change Launch at Login"
            alert.informativeText = error.localizedDescription
            alert.runModal()
        }
    }
}

final class TranslatorPanel: NSPanel {
    override var canBecomeKey: Bool { true }
}
