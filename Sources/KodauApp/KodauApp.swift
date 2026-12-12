import Foundation
import AppKit
import SwiftUI
import KodauCore

@main
@MainActor
public final class KodauApplicationMain {
    private static var delegate: KodauAppDelegate?

    public static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.regular)
        let appDelegate = KodauAppDelegate()
        delegate = appDelegate
        app.delegate = appDelegate
        app.run()
    }
}

@MainActor
public final class KodauAppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {

    private var appState: AppState!
    private var statusItem: NSStatusItem?
    private var dashboardWindow: NSWindow?

    public func applicationDidFinishLaunching(_ notification: Notification) {
        setupMainMenu()

        appState = AppState()
        appState.voice.start(appState)
        appState.onMenuBarStateChanged = { [weak self] in
            self?.refreshStatusItem()
        }

        if CommandLine.arguments.contains(KodauMenu.settingsArgument) {
            appState.selectedTab = .settings
            appState.showAPIKeyDialog = false
        }
        DistributedNotificationCenter.default().addObserver(
            self, selector: #selector(receiveSettingsRequest(_:)), name: KodauMenu.settingsRequest,
            object: String(ProcessInfo.processInfo.processIdentifier)
        )
        setupStatusItem()
        showDashboardWindow(openAPIKeyDialog: appState.showAPIKeyDialog)
    }

    public func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        // Keep Kodau running persistently in the macOS Menu Bar
        return false
    }

    public func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            showDashboardWindow(openAPIKeyDialog: false)
        }
        return true
    }

    public func applicationWillTerminate(_ notification: Notification) {
        DistributedNotificationCenter.default().removeObserver(self)
        cancelPendingMenu()
        appState?.voice.stop()
        appState?.interceptor.stop()
        appState?.candidatePanel.hide()
    }

    // MARK: - Window Management

    public func showDashboardWindow(openAPIKeyDialog: Bool) {
        if dashboardWindow == nil {
            let rootView = DashboardView()
                .environmentObject(appState)
            let hostingController = NSHostingController(rootView: rootView)

            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 1080, height: 744),
                styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                backing: .buffered,
                defer: false
            )
            window.title = "Kodau"
            window.titlebarAppearsTransparent = true
            window.titleVisibility = .hidden
            window.backgroundColor = NSColor(srgbRed: 0.045, green: 0.051, blue: 0.105, alpha: 1)
            window.appearance = NSAppearance(named: .darkAqua)
            window.minSize = NSSize(width: 920, height: 620)
            window.contentViewController = hostingController
            // Hosting installs the view at its fitting size. Set the initial size afterwards.
            let room = (window.screen ?? NSScreen.main)?.visibleFrame.size ?? NSSize(width: 1080, height: 744)
            window.setContentSize(NSSize(width: min(1080, max(920, room.width - 48)),
                                         height: min(744, max(620, room.height - 36))))
            window.isReleasedWhenClosed = false
            window.delegate = self
            window.center()
            self.dashboardWindow = window
        }

        if dashboardWindow?.isMiniaturized == true { dashboardWindow?.deminiaturize(nil) }
        dashboardWindow?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)

        if openAPIKeyDialog {
            appState.showAPIKeyDialog = true
        }
    }

    public func windowShouldClose(_ sender: NSWindow) -> Bool {
        // Hide window instead of destroying it so Menu Bar stays active
        sender.orderOut(nil)
        return false
    }

    // MARK: - Menu Bar (NSStatusItem)

    private func setupStatusItem() {
        refreshStatusItem()
    }

    /// Kodau.app's own icon is only needed while it has something to say that macOS's input menu cannot:
    /// KodauIM still needs setting up, or the legacy event tap is doing the typing. Once Kodau is an enabled
    /// input source, its own input menu (modes and settings) takes over and this icon would be a duplicate.
    /// Deliberately independent of which source is *selected*, so the icon doesn't flicker on every ⌃Space.
    private var shouldShowStatusItem: Bool {
        if appState.config.alwaysShowMenuBarIcon || appState.config.legacyEventTapEnabled { return true }
        switch appState.kodauIMStatus {
        case .notInstalled, .installedNotEnabled: return true
        case .enabledNotSelected, .active: return false
        }
    }

    private func refreshStatusItem() {
        guard shouldShowStatusItem else {
            cancelPendingMenu()
            if let statusItem {
                NSStatusBar.system.removeStatusItem(statusItem)
                self.statusItem = nil
            }
            return
        }
        let statusItem = self.statusItem ?? NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        self.statusItem = statusItem

        if let button = statusItem.button {
            button.title = appState.menuBarTitle
            button.font = NSFont.monospacedSystemFont(ofSize: 12, weight: .bold)
            button.target = self
            button.action = #selector(statusButtonClicked(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
            let state = appState.isSecureInputActive ? "Tạm dừng để bảo vệ mật khẩu"
                : (appState.config.isInputEnabled ? appState.config.typingMode.displayName : "Bộ gõ đang tắt")
            button.toolTip = "Kodau · \(state)\nNhấp đúp để mở Cài đặt"
            button.setAccessibilityLabel("Kodau · \(state)")
        }
    }

    // A permanent NSStatusItem.menu would intercept clicks before we can detect a double click.
    private func cancelPendingMenu() {
        NSObject.cancelPreviousPerformRequests(withTarget: self, selector: #selector(showStatusMenu), object: nil)
    }

    @objc private func statusButtonClicked(_ sender: NSStatusBarButton) {
        cancelPendingMenu()
        guard let event = NSApp.currentEvent, event.type == .leftMouseUp,
              !event.modifierFlags.contains(.control), event.clickCount > 0 else {
            showStatusMenu() // Right click, Control-click or keyboard activation.
            return
        }
        if event.clickCount >= 2 {
            handleOpenSettings()
        } else {
            perform(#selector(showStatusMenu), with: nil, afterDelay: NSEvent.doubleClickInterval)
        }
    }

    @objc private func showStatusMenu() {
        guard let button = statusItem?.button else { return }
        button.highlight(true)
        defer { button.highlight(false) }
        let y = button.isFlipped ? button.bounds.maxY : button.bounds.minY
        buildStatusMenu().popUp(positioning: nil, at: NSPoint(x: 0, y: y), in: button)
    }

    private func buildStatusMenu() -> NSMenu {
        let menu = NSMenu()
        func add(_ title: String, _ action: Selector) -> NSMenuItem {
            let item = menu.addItem(withTitle: title, action: action, keyEquivalent: "")
            item.target = self
            return item
        }
        let config = appState.config
        for command in KodauMenu.commands {
            let title = command.title(for: config)
            switch command {
            case .settings: _ = add(title, #selector(handleOpenSettings))
            case .separator: menu.addItem(.separator())
            case .toggle: _ = add(title, #selector(handleToggleInput))
            case .mode(let mode):
                let item = add(title, #selector(handleSelectMode(_:)))
                item.representedObject = mode.rawValue
                item.state = config.typingMode == mode ? .on : .off
            }
        }
        menu.addItem(.separator())
        switch appState.kodauIMStatus {
        case .enabledNotSelected: _ = add("Chọn nguồn nhập Kodau", #selector(handleSelectKodauIM))
        case .installedNotEnabled: _ = add("Thêm nguồn nhập…", #selector(handleOpenInputSources))
        case .active, .notInstalled: break
        }
        if config.legacyEventTapEnabled && !appState.accessibilityGranted {
            _ = add("Cấp quyền Trợ năng…", #selector(handleOpenAccessibility))
        }
        _ = add("Thoát Kodau", #selector(handleQuit))
        return menu
    }

    // MARK: - Menu Bar Actions

    @objc private func handleSelectKodauIM() {
        appState.selectKodauIM()
    }

    @objc private func handleOpenInputSources() {
        appState.openInputSourcesSettings()
    }

    @objc private func handleSelectMode(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let mode = TypingMode(rawValue: raw) else { return }
        appState.setMode(mode)
    }

    @objc private func handleToggleInput() {
        appState.toggleInputEnabled()
    }

    @objc private func receiveSettingsRequest(_ notification: Notification) {
        handleOpenSettings()
    }

    @objc private func handleOpenSettings() {
        appState.selectedTab = .settings
        showDashboardWindow(openAPIKeyDialog: false)
    }

    @objc private func handleOpenAPIKeyDialog() {
        showDashboardWindow(openAPIKeyDialog: true)
    }

    @objc private func handleOpenDashboard() {
        showDashboardWindow(openAPIKeyDialog: false)
    }

    @objc private func handleOpenAccessibility() {
        appState.openAccessibilitySettings()
    }

    @objc private func handleQuit() {
        NSApp.terminate(nil)
    }

    // MARK: - Standard macOS Main Menu (enables Cmd+C/V/X/A/Z in TextFields & SecureFields)

    private var aboutPanel: NSWindow?

    @objc private func showAbout() {
        if aboutPanel == nil {
            let window = NSWindow(contentViewController: NSHostingController(rootView: KodauAbout()))
            window.styleMask = [.titled, .closable, .fullSizeContentView]
            window.title = "Giới thiệu koDau"
            window.titlebarAppearsTransparent = true
            window.titleVisibility = .hidden
            window.appearance = NSAppearance(named: .darkAqua)
            window.isReleasedWhenClosed = false
            window.center()
            aboutPanel = window
        }
        aboutPanel?.makeKeyAndOrderFront(nil)
    }

    private func setupMainMenu() {
        let mainMenu = NSMenu()

        // App Menu
        let appMenuItem = NSMenuItem()
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "Giới thiệu koDau và nhà tài trợ…", action: #selector(showAbout), keyEquivalent: "").target = self
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Mở Kodau", action: #selector(handleOpenDashboard), keyEquivalent: "")
        appMenu.addItem(withTitle: "Cài đặt Kodau…", action: #selector(handleOpenSettings), keyEquivalent: ",")
        appMenu.addItem(withTitle: "Nhập Gemini API Key...", action: #selector(handleOpenAPIKeyDialog), keyEquivalent: "k")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Ẩn Kodau", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Thoát Kodau", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appMenuItem.submenu = appMenu
        mainMenu.addItem(appMenuItem)

        // Edit Menu (essential for Cmd+V pasting API keys!)
        let editMenuItem = NSMenuItem()
        let editMenu = NSMenu(title: "Sửa")
        editMenu.addItem(withTitle: "Hoàn tác", action: Selector(("undo:")), keyEquivalent: "z")
        editMenu.addItem(withTitle: "Làm lại", action: Selector(("redo:")), keyEquivalent: "Z")
        editMenu.addItem(.separator())
        editMenu.addItem(withTitle: "Cắt", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "Sao chép", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "Dán", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "Chọn tất cả", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editMenuItem.submenu = editMenu
        mainMenu.addItem(editMenuItem)

        // Window Menu
        let windowMenuItem = NSMenuItem()
        let windowMenu = NSMenu(title: "Cửa sổ")
        windowMenu.addItem(withTitle: "Đóng cửa sổ", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        windowMenu.addItem(withTitle: "Thu nhỏ", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        windowMenuItem.submenu = windowMenu
        mainMenu.addItem(windowMenuItem)

        NSApp.mainMenu = mainMenu
    }
}
