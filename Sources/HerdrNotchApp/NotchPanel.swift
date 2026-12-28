import AppKit
import HerdrNotchCore
import SwiftUI

struct NotchLayout: Equatable {
    let compact: NotchPresentation
    let expanded: NotchPresentation
    let isExpanded: Bool
    let expansion: CGFloat

    var hasPhysicalNotch: Bool { compact.hasPhysicalNotch }
    var notchWidth: CGFloat { compact.notchWidth }
    var topHeight: CGFloat { compact.topHeight }
    var expandedWidth: CGFloat { expanded.frame.width }
    var size: CGSize {
        CGSize(
            width: compact.frame.width + (expanded.frame.width - compact.frame.width) * expansion,
            height: compact.frame.height + (expanded.frame.height - compact.frame.height) * expansion
        )
    }

    func contains(_ point: CGPoint, in windowFrame: CGRect) -> Bool {
        let rect = CGRect(origin: .zero, size: size)
        let local = CGPoint(
            x: point.x - (windowFrame.midX - size.width / 2),
            y: windowFrame.maxY - point.y
        )
        return NotchSurface(hasPhysicalNotch: hasPhysicalNotch, expansion: expansion)
            .path(in: rect).contains(local)
    }
}

@MainActor
final class NotchModel: ObservableObject {
    @Published var state = NotchState()
    @Published var layout: NotchLayout?
    @Published var startedAt = Date.now
}

private final class NonActivatingPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        frameRect
    }
}

private final class NotchHostingView: NSHostingView<NotchView> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

@MainActor
final class NotchPanelController {
    private let model = NotchModel()
    private let panel = NonActivatingPanel(
        contentRect: .zero,
        styleMask: [.borderless, .nonactivatingPanel],
        backing: .buffered,
        defer: true
    )
    private var controller: NotchController
    private var tickAt: TimeInterval?
    private var progress: CGFloat = 0
    private var expansion: CGFloat { progress * progress * (3 - 2 * progress) }
    private var timer: Timer?
    private var screens: [NotchScreen] = []
    private var activePreview: Expression?
    private var lastConnection: BridgeConnection = .disconnected
    var didDismissPreview: (() -> Void)?
    var didChangeConnection: ((BridgeConnection) -> Void)?

    init(focusExecutor: any AgentFocusExecutor = MacOSHerdrFocusExecutor.make()) {
        self.controller = NotchController(focusExecutor: focusExecutor)
        panel.title = "Herdr Notch"
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.isFloatingPanel = true
        panel.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.mainMenuWindow)) + 3)
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.alphaValue = 0
        panel.ignoresMouseEvents = true
        panel.acceptsMouseMovedEvents = true

        let hostingView = NotchHostingView(
            rootView: NotchView(
                model: model,
                expand: { [weak self] in self?.expand() },
                focus: { [weak self] agent in self?.focus(agent) },
                dismiss: { [weak self] agent in self?.dismiss(agent) }
            ))
        hostingView.sizingOptions = []
        panel.contentView = hostingView
        updateScreens()
    }

    func receive(_ snapshot: HerdrSnapshot) {
        let now = ProcessInfo.processInfo.systemUptime
        controller.receive(snapshot, at: now)
        syncModel()
        tick()
    }

    func showPreview(_ expression: Expression?) {
        activePreview = expression
        tickAt = nil
        progress = 0
        model.startedAt = .now
        let now = ProcessInfo.processInfo.systemUptime
        controller.setPreview(expression?.avatarExpression, at: now)
        syncModel()
        tick()
    }

    func updateScreens() {
        screens = NSScreen.screens.compactMap { screen in
            let key = NSDeviceDescriptionKey("NSScreenNumber")
            guard let id = screen.deviceDescription[key] as? NSNumber else { return nil }
            return NotchScreen(
                id: id.uint32Value,
                frame: screen.frame,
                menuBarHeight: NSStatusBar.system.thickness,
                topSafeAreaInset: screen.safeAreaInsets.top,
                auxiliaryTopLeftArea: screen.auxiliaryTopLeftArea,
                auxiliaryTopRightArea: screen.auxiliaryTopRightArea
            )
        }
        if controller.state.mode != .hidden {
            tick()
        }
    }

    private func expand() {
        let now = ProcessInfo.processInfo.systemUptime
        controller.expand(at: now)
        syncModel()
        tick()
    }

    private func focus(_ agent: PresentedAgent) {
        let target = NotchAgentTarget(address: agent.address, isDismissed: agent.isDismissed)
        let nextMode = controller.selectAgent(target, mode: controller.state.mode)
        if nextMode != .expanded {
            controller.collapse(at: ProcessInfo.processInfo.systemUptime)
        }
        syncModel()
        tick()
    }

    private func dismiss(_ agent: PresentedAgent) {
        let now = ProcessInfo.processInfo.systemUptime
        let hadPreview = activePreview != nil
        controller.dismiss(agentAddress: agent.address, at: now)
        if hadPreview && controller.state.mode == .hidden {
            activePreview = nil
            didDismissPreview?()
            return
        }
        syncModel()
        tick()
    }

    private func syncModel() {
        if model.state != controller.state {
            model.state = controller.state
        }
        if controller.state.connection != lastConnection {
            lastConnection = controller.state.connection
            didChangeConnection?(lastConnection)
        }
    }

    private func tick() {
        timer?.invalidate()
        timer = nil

        let now = ProcessInfo.processInfo.systemUptime
        controller.tick(at: now)
        syncModel()

        let mode = controller.state.mode
        guard mode != .hidden else {
            progress = 0
            tickAt = nil
            panel.alphaValue = 0
            panel.ignoresMouseEvents = true
            panel.orderOut(nil)
            model.layout = nil
            if controller.state.connection == .connected {
                scheduleTick(after: 1.0)
            }
            return
        }

        let pointer = NSEvent.mouseLocation
        guard let target = controller.update(screens: screens, pointer: pointer, mode: mode) else {
            panel.ignoresMouseEvents = true
            panel.alphaValue = 0
            panel.orderOut(nil)
            model.layout = nil
            return
        }
        var lockedGeometry = controller
        let targetScreen = screens.filter { $0.id == target.screenID }
        guard
            let compact = lockedGeometry.update(screens: targetScreen, pointer: pointer, mode: .compact),
            let expanded = lockedGeometry.update(screens: targetScreen, pointer: pointer, mode: .expanded)
        else { return }

        let frame = expanded.frame
        let priorLayout = NotchLayout(
            compact: compact, expanded: expanded, isExpanded: mode == .expanded, expansion: expansion)
        let isInside = priorLayout.contains(pointer, in: frame)
        controller.setHovering(isInside, at: now)
        controller.tick(at: now)
        syncModel()

        let currentMode = controller.state.mode
        let elapsed = now - (tickAt ?? now)
        let step = elapsed / 0.18
        progress = currentMode == .expanded ? min(1, progress + step) : max(0, progress - step)
        tickAt = now
        let layout = NotchLayout(
            compact: compact, expanded: expanded, isExpanded: currentMode == .expanded, expansion: expansion)
        if model.layout != layout {
            model.layout = layout
        }
        if panel.frame != frame {
            panel.setFrame(frame, display: true)
        }
        panel.ignoresMouseEvents = !layout.contains(pointer, in: frame)
        if !panel.isVisible {
            panel.alphaValue = 1
            panel.orderFrontRegardless()
        }

        let nearPanel = frame.insetBy(dx: -120, dy: -120).contains(pointer)
        let isTransitioning =
            (currentMode == .expanded && expansion < 1) || (currentMode == .compact && expansion > 0)
        let interval: TimeInterval = isTransitioning ? 1.0 / 60 : (nearPanel ? 1.0 / 30 : 0.1)
        scheduleTick(after: interval)
    }

    private func scheduleTick(after interval: TimeInterval) {
        let timer = Timer(timeInterval: interval, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        self.timer = timer
        RunLoop.main.add(timer, forMode: .common)
    }
}
