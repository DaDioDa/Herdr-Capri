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
    private static let audioMenuTitle = "Notification Sound: Off (Handled by Herdr)"

    private var statusItem: NSStatusItem?
    private var panel: NotchPanelController?
    private var bridgeServer: NotchBridgeServer?
    private var connection: BridgeConnection = .disconnected
    private var bridgeStartError: String?
    private let launchAtLogin = LaunchAtLoginController(service: SMAppServiceLaunchAtLoginService())

    func applicationDidFinishLaunching(_ notification: Notification) {
        let panel = NotchPanelController()
        self.panel = panel
        panel.didDismissPreview = { [weak self] in self?.updateMenu() }
        panel.didChangeConnection = { [weak self] connection in self?.setConnection(connection) }

        let server = NotchBridgeServer { [weak panel] snapshot in
            Task { @MainActor in
                panel?.receive(snapshot)
            }
        }
        self.bridgeServer = server
        Task { [weak self] in
            do {
                _ = try await server.start()
                self?.bridgeStartError = nil
                self?.updateMenu()
            } catch {
                self?.bridgeStartError = String(describing: error)
                self?.updateMenu()
            }
        }

        let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        self.statusItem = statusItem
        statusItem.button?.image = Self.makeMenuBarIcon()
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

    private func setPreview(_ expression: AvatarExpression?) {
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

    private var bridgeStatusTitle: String {
        if let bridgeStartError {
            return "Bridge: Error (\(bridgeStartError))"
        }
        switch connection {
        case .disconnected:
            return "Bridge: Waiting for Herdr"
        case .connected:
            return "Bridge: Connected"
        }
    }

    private var launchAtLoginTitle: String {
        switch launchAtLogin.status {
        case .requiresApproval:
            "Launch at Login (Approval Needed)"
        case .notRegistered, .enabled, .notFound:
            "Launch at Login"
        }
    }

    private func populateMenu(_ menu: NSMenu) {
        menu.removeAllItems()

        let activePreview = panel?.activePreview

        let bridge = NSMenuItem(title: bridgeStatusTitle, action: nil, keyEquivalent: "")
        bridge.isEnabled = false
        menu.addItem(bridge)
        menu.addItem(.separator())

        for expression in AvatarExpression.allCases {
            let item = NSMenuItem(
                title: "Preview \(expression.title)",
                action: #selector(selectPreview(_:)),
                keyEquivalent: ""
            )
            item.target = self
            item.representedObject = expression.rawValue
            item.state = expression == activePreview ? .on : .off
            menu.addItem(item)
        }

        let clear = NSMenuItem(title: "Clear Preview (Hidden)", action: #selector(clearPreview), keyEquivalent: "")
        clear.target = self
        clear.isEnabled = activePreview != nil
        menu.addItem(clear)
        menu.addItem(.separator())

        let loginItem = NSMenuItem(
            title: launchAtLoginTitle,
            action: #selector(toggleLaunchAtLogin),
            keyEquivalent: ""
        )
        loginItem.target = self
        loginItem.state = launchAtLogin.isEnabled ? .on : .off
        menu.addItem(loginItem)

        let audioItem = NSMenuItem(title: Self.audioMenuTitle, action: nil, keyEquivalent: "")
        audioItem.isEnabled = false
        menu.addItem(audioItem)
        menu.addItem(.separator())

        let quit = NSMenuItem(
            title: "Quit Herdr Notch", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        quit.target = NSApp
        menu.addItem(quit)
    }

    @objc private func selectPreview(_ sender: NSMenuItem) {
        guard let value = sender.representedObject as? String,
            let expression = AvatarExpression(rawValue: value)
        else {
            return
        }
        setPreview(panel?.activePreview == expression ? nil : expression)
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

    private static func makeMenuBarIcon() -> NSImage {
        let size = NSSize(width: 22, height: 18)
        let image = NSImage(size: size, flipped: true) { _ in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }

            let band = CGRect(x: 1, y: 3.5, width: 20, height: 11)
            let framePath = CGPath(roundedRect: band, cornerWidth: 2, cornerHeight: 2, transform: nil)
            context.setFillColor(NSColor.black.cgColor)
            context.addPath(framePath)
            context.fillPath()

            context.setBlendMode(.clear)
            context.addPath(makeEyePath(mirrored: false, midX: size.width / 2))
            context.addPath(makeEyePath(mirrored: true, midX: size.width / 2))
            context.fillPath()

            context.setBlendMode(.normal)
            context.setFillColor(NSColor.black.cgColor)
            let leftPupil = CGRect(x: 5.2, y: 8.6, width: 2.6, height: 2.6)
            let rightPupil = CGRect(x: size.width - 5.2 - 2.6, y: 8.6, width: 2.6, height: 2.6)
            context.fillEllipse(in: leftPupil)
            context.fillEllipse(in: rightPupil)
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "Herdr Notch"
        return image
    }

    private static func makeEyePath(mirrored: Bool, midX: CGFloat) -> CGPath {
        let mapX: (CGFloat) -> CGFloat = { x in mirrored ? (midX * 2 - x) : x }
        let path = CGMutablePath()
        path.move(to: CGPoint(x: mapX(2.4), y: 5.2))
        path.addQuadCurve(
            to: CGPoint(x: mapX(9.8), y: 8.7),
            control: CGPoint(x: mapX(6.8), y: 5.4)
        )
        path.addQuadCurve(
            to: CGPoint(x: mapX(8.4), y: 12.6),
            control: CGPoint(x: mapX(9.7), y: 11.4)
        )
        path.addQuadCurve(
            to: CGPoint(x: mapX(3.8), y: 12.0),
            control: CGPoint(x: mapX(6.0), y: 13.4)
        )
        path.addQuadCurve(
            to: CGPoint(x: mapX(2.4), y: 5.2),
            control: CGPoint(x: mapX(2.3), y: 9.2)
        )
        path.closeSubpath()
        return path
    }
}
