import AppKit
import HerdrNotchCore
import SwiftUI

@MainActor
final class NotchModel: ObservableObject {
    @Published var state = NotchState()
    @Published var geometry: NotchGeometry?
    @Published var isExpanded = false
    @Published var isVisible = false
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
    private static let activePollInterval: TimeInterval = 1.0 / 60
    private static let idlePollInterval: TimeInterval = 1.0 / 8
    private static let nearPanelMargin: CGFloat = 120
    private static let screenLockedNotification = Notification.Name("com.apple.screenIsLocked")
    private static let screenUnlockedNotification = Notification.Name("com.apple.screenIsUnlocked")

    private let model = NotchModel()
    private let panel = NonActivatingPanel(
        contentRect: .zero,
        styleMask: [.borderless, .nonactivatingPanel],
        backing: .buffered,
        defer: true
    )
    private var controller: NotchController
    private var timer: Timer?
    private var hideTimer: Timer?
    private var screens: [NotchScreen] = []
    private var lastConnection: BridgeConnection = .disconnected
    private var isPollingSuspended = false
    private var workspaceObservers: [NSObjectProtocol] = []
    private var distributedObservers: [NSObjectProtocol] = []

    var activePreview: AvatarExpression? { controller.preview }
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
        observeSystemActivity()
        updateScreens()
    }

    func receive(_ snapshot: HerdrSnapshot) {
        let now = ProcessInfo.processInfo.systemUptime
        controller.receive(snapshot, at: now)
        syncModel()
        tick()
    }

    func showPreview(_ expression: AvatarExpression?) {
        if expression != nil {
            model.startedAt = .now
        }
        let now = ProcessInfo.processInfo.systemUptime
        controller.setPreview(expression, at: now)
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
        tick()
    }

    private func observeSystemActivity() {
        let workspaceCenter = NSWorkspace.shared.notificationCenter
        workspaceObservers.append(
            workspaceCenter.addObserver(
                forName: NSWorkspace.willSleepNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor in self?.suspendPolling() }
            }
        )
        workspaceObservers.append(
            workspaceCenter.addObserver(
                forName: NSWorkspace.didWakeNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor in self?.resumePolling() }
            }
        )

        let distributedCenter = DistributedNotificationCenter.default()
        distributedObservers.append(
            distributedCenter.addObserver(
                forName: Self.screenLockedNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor in self?.suspendPolling() }
            }
        )
        distributedObservers.append(
            distributedCenter.addObserver(
                forName: Self.screenUnlockedNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor in self?.resumePolling() }
            }
        )
    }

    private func suspendPolling() {
        isPollingSuspended = true
        timer?.invalidate()
        timer = nil
    }

    private func resumePolling() {
        isPollingSuspended = false
        tick()
    }

    private func expand() {
        let now = ProcessInfo.processInfo.systemUptime
        controller.expand(at: now)
        syncModel()
        tick()
    }

    private func focus(_ agent: PresentedAgent) {
        let target = NotchAgentTarget(address: agent.address)
        let nextMode = controller.selectAgent(target, mode: controller.state.mode)
        if nextMode != .expanded {
            controller.collapse(at: ProcessInfo.processInfo.systemUptime)
        }
        syncModel()
        tick()
    }

    private func dismiss(_ agent: PresentedAgent) {
        let now = ProcessInfo.processInfo.systemUptime
        let hadPreview = controller.preview != nil
        controller.dismiss(agentAddress: agent.address, at: now)
        if hadPreview && controller.preview == nil {
            didDismissPreview?()
        }
        syncModel()
        tick()
    }

    private func syncModel() {
        if controller.state.mode != .hidden && model.state != controller.state {
            model.state = controller.state
        }
        if controller.state.connection != lastConnection {
            lastConnection = controller.state.connection
            didChangeConnection?(lastConnection)
        }
    }

    private func hidePanel() {
        hideTimer?.invalidate()
        hideTimer = nil
        panel.alphaValue = 0
        panel.ignoresMouseEvents = true
        panel.orderOut(nil)
        model.isExpanded = false
        model.isVisible = false
        model.geometry = nil
        if model.state != controller.state {
            model.state = controller.state
        }
    }

    private func beginExitAnimation() {
        panel.ignoresMouseEvents = true
        if model.isVisible || model.isExpanded {
            withAnimation(.spring(duration: 0.26, bounce: 0.0)) {
                model.isExpanded = false
                model.isVisible = false
            }
        }
        guard hideTimer == nil else { return }
        let timer = Timer(timeInterval: 0.32, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.controller.state.mode == .hidden else { return }
                self.hidePanel()
            }
        }
        hideTimer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    private func tick() {
        timer?.invalidate()
        timer = nil

        let now = ProcessInfo.processInfo.systemUptime
        controller.tick(at: now)
        syncModel()

        let pointer = NSEvent.mouseLocation
        var mode = controller.state.mode
        if mode == .hidden {
            guard let hiddenTarget = controller.update(screens: screens, pointer: pointer, mode: .hidden) else {
                handleHiddenMode(target: nil, pointer: pointer)
                return
            }
            let isInside = hiddenTarget.hitRect.contains(pointer)
            controller.setHovering(isInside, at: now)
            controller.tick(at: now)
            syncModel()
            mode = controller.state.mode
            if mode == .hidden {
                handleHiddenMode(target: hiddenTarget, pointer: pointer)
                return
            }
        }

        hideTimer?.invalidate()
        hideTimer = nil

        guard let target = controller.update(screens: screens, pointer: pointer, mode: mode) else {
            hidePanel()
            return
        }
        guard let geometry = geometry(for: target.screenID, pointer: pointer) else {
            return
        }

        let frame = geometry.expanded.frame
        let isInside = geometry.contains(pointer, in: frame, isExpanded: mode == .expanded)
        controller.setHovering(isInside, at: now)
        controller.tick(at: now)
        syncModel()

        let shouldExpand = controller.state.mode == .expanded
        updatePanelPresentation(
            geometry: geometry,
            frame: frame,
            pointer: pointer,
            shouldExpand: shouldExpand
        )
        scheduleNextPoll(shouldExpand: shouldExpand, frame: frame, pointer: pointer)
    }

    private func handleHiddenMode(target: NotchPresentation?, pointer: CGPoint) {
        if panel.isVisible && model.geometry != nil {
            beginExitAnimation()
        } else {
            hidePanel()
        }
        if let target {
            scheduleNextPoll(shouldExpand: false, frame: target.hitRect, pointer: pointer)
        } else if controller.state.connection == .connected {
            scheduleTick(after: 1.0)
        }
    }

    private func geometry(for screenID: UInt32, pointer: CGPoint) -> NotchGeometry? {
        var probe = controller
        let targetScreen = screens.filter { $0.id == screenID }
        guard
            let compact = probe.update(screens: targetScreen, pointer: pointer, mode: .compact),
            let expanded = probe.update(screens: targetScreen, pointer: pointer, mode: .expanded)
        else {
            return nil
        }
        return NotchGeometry(compact: compact, expanded: expanded)
    }

    private func updatePanelPresentation(
        geometry: NotchGeometry,
        frame: CGRect,
        pointer: CGPoint,
        shouldExpand: Bool
    ) {
        if model.geometry != geometry {
            model.geometry = geometry
        }
        if panel.frame != frame {
            panel.setFrame(frame, display: true)
        }
        panel.ignoresMouseEvents = !geometry.contains(pointer, in: frame, isExpanded: shouldExpand)

        let wasHidden = !panel.isVisible
        if wasHidden {
            model.startedAt = .now
            model.isVisible = false
            model.isExpanded = false
            panel.alphaValue = 1
            panel.orderFrontRegardless()
            DispatchQueue.main.async { [weak self] in
                guard let self, self.controller.state.mode != .hidden else { return }
                withAnimation(.spring(duration: 0.34, bounce: 0.12)) {
                    self.model.isVisible = true
                    self.model.isExpanded = self.controller.state.mode == .expanded
                }
            }
        } else {
            if !model.isVisible {
                withAnimation(.spring(duration: 0.34, bounce: 0.12)) {
                    model.isVisible = true
                }
            }
            if model.isExpanded != shouldExpand {
                let animation: Animation =
                    shouldExpand
                    ? .spring(duration: 0.36, bounce: 0.14)
                    : .spring(duration: 0.30, bounce: 0.06)
                withAnimation(animation) {
                    model.isExpanded = shouldExpand
                }
            }
        }
    }

    private func scheduleNextPoll(shouldExpand: Bool, frame: CGRect, pointer: CGPoint) {
        let nearPanel = frame.insetBy(dx: -Self.nearPanelMargin, dy: -Self.nearPanelMargin).contains(pointer)
        let interval = (shouldExpand || nearPanel) ? Self.activePollInterval : Self.idlePollInterval
        scheduleTick(after: interval)
    }

    private func scheduleTick(after interval: TimeInterval) {
        guard !isPollingSuspended else { return }
        let timer = Timer(timeInterval: interval, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        self.timer = timer
        RunLoop.main.add(timer, forMode: .common)
    }
}
