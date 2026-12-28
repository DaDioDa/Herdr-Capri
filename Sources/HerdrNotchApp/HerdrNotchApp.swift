import AppKit
import HerdrNotchCore
import ServiceManagement

@main
enum HerdrNotchApp {
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.setActivationPolicy(.accessory)
        app.delegate = delegate
        withExtendedLifetime(delegate) {
            app.run()
        }
    }
}

private struct SMAppServiceLaunchAtLoginService: LaunchAtLoginService {
    var status: LaunchAtLoginStatus {
        switch SMAppService.mainApp.status {
        case .enabled:
            .enabled
        case .notRegistered:
            .notRegistered
        case .requiresApproval:
            .requiresApproval
        case .notFound:
            .notFound
        @unknown default:
            .notFound
        }
    }

    func register() throws {
        try SMAppService.mainApp.register()
    }

    func unregister() throws {
        try SMAppService.mainApp.unregister()
    }
}

@MainActor
private final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem?
    private var panel: NotchPanelController?
    private var bridgeServer: NotchBridgeServer?
    private var connection: BridgeConnection = .disconnected
    private var preview: Expression?
    private let launchAtLogin = LaunchAtLoginController(service: SMAppServiceLaunchAtLoginService())
    private let audioPreference = NotchAudioPreference.default

    func applicationDidFinishLaunching(_ notification: Notification) {
        let panel = NotchPanelController()
        self.panel = panel
        panel.didDismissPreview = { [weak self] in self?.setPreview(nil) }
        panel.didChangeConnection = { [weak self] connection in self?.setConnection(connection) }

        let server = NotchBridgeServer { [weak panel] snapshot in
            Task { @MainActor in
                panel?.receive(snapshot)
            }
        }
        self.bridgeServer = server
        Task {
            _ = try? await server.start()
        }

        let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        self.statusItem = statusItem
        statusItem.button?.image = NSImage(
            systemSymbolName: "eyes",
            accessibilityDescription: "Herdr Notch"
        )
        statusItem.button?.toolTip = "Herdr Notch"
        updateMenu()

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(updateScreens),
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )
    }

    func applicationWillTerminate(_ notification: Notification) {
        bridgeServer?.stop()
    }

    func menuWillOpen(_ menu: NSMenu) {
        populateMenu(menu)
    }

    private func setConnection(_ connection: BridgeConnection) {
        guard self.connection != connection else { return }
        self.connection = connection
        updateMenu()
    }

    private func setPreview(_ expression: Expression?) {
        preview = expression
        panel?.showPreview(expression)
        updateMenu()
    }

    private func updateMenu() {
        let menu = statusItem?.menu ?? NSMenu()
        menu.delegate = self
        menu.autoenablesItems = false
        populateMenu(menu)
        if statusItem?.menu !== menu {
            statusItem?.menu = menu
        }
    }

    private func populateMenu(_ menu: NSMenu) {
        menu.removeAllItems()

        let bridge = NSMenuItem(title: connection.menuBarTitle, action: nil, keyEquivalent: "")
        bridge.isEnabled = false
        menu.addItem(bridge)
        menu.addItem(.separator())

        for expression in Expression.allCases {
            let item = NSMenuItem(
                title: "Preview \(expression.title)",
                action: #selector(selectPreview(_:)),
                keyEquivalent: ""
            )
            item.target = self
            item.representedObject = expression.rawValue
            item.state = expression == preview ? .on : .off
            menu.addItem(item)
        }

        let clear = NSMenuItem(title: "Clear Preview (Hidden)", action: #selector(clearPreview), keyEquivalent: "")
        clear.target = self
        clear.isEnabled = preview != nil
        menu.addItem(clear)
        menu.addItem(.separator())

        let loginItem = NSMenuItem(
            title: launchAtLogin.menuBarTitle,
            action: #selector(toggleLaunchAtLogin),
            keyEquivalent: ""
        )
        loginItem.target = self
        loginItem.state = launchAtLogin.isEnabled ? .on : .off
        menu.addItem(loginItem)

        let audioItem = NSMenuItem(title: audioPreference.menuBarTitle, action: nil, keyEquivalent: "")
        audioItem.isEnabled = false
        menu.addItem(audioItem)
        menu.addItem(.separator())

        let quit = NSMenuItem(
            title: "Quit Herdr Notch", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        quit.target = NSApp
        menu.addItem(quit)
    }

    @objc private func selectPreview(_ sender: NSMenuItem) {
        guard let value = sender.representedObject as? String, let expression = Expression(rawValue: value) else {
            return
        }
        setPreview(preview == expression ? nil : expression)
    }

    @objc private func clearPreview() {
        setPreview(nil)
    }

    @objc private func toggleLaunchAtLogin() {
        launchAtLogin.toggle()
        updateMenu()
    }

    @objc private func updateScreens() {
        panel?.updateScreens()
    }
}
