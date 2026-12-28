import AppKit
import HerdrNotchCore
import SwiftUI

struct NotchGeometry: Equatable {
    let compact: NotchPresentation
    let expanded: NotchPresentation

    var hasPhysicalNotch: Bool { compact.hasPhysicalNotch }
    var notchWidth: CGFloat { compact.notchWidth }
    var topHeight: CGFloat { compact.topHeight }
    var expandedWidth: CGFloat { expanded.frame.width }
    var earWidth: CGFloat { max(0, (compact.frame.width - notchWidth) / 2) }

    func size(expansion: CGFloat, visibility: CGFloat) -> CGSize {
        let clampedExpansion = max(0, expansion)
        let clampedVisibility = max(0, visibility)
        let targetWidth =
            compact.frame.width + (expanded.frame.width - compact.frame.width) * clampedExpansion
        let targetHeight =
            compact.frame.height + (expanded.frame.height - compact.frame.height) * clampedExpansion
        if hasPhysicalNotch {
            return CGSize(
                width: max(0, notchWidth + (targetWidth - notchWidth) * clampedVisibility),
                height: max(0, topHeight + (targetHeight - topHeight) * clampedVisibility)
            )
        }
        return CGSize(
            width: max(0, targetWidth * (0.86 + 0.14 * clampedVisibility)),
            height: max(0, targetHeight * clampedVisibility)
        )
    }

    func contains(_ point: CGPoint, in windowFrame: CGRect, isExpanded: Bool) -> Bool {
        let expansion: CGFloat = isExpanded ? 1 : 0
        let currentSize = size(expansion: expansion, visibility: 1)
        let rect = CGRect(origin: .zero, size: currentSize)
        let local = CGPoint(
            x: point.x - (windowFrame.midX - currentSize.width / 2),
            y: windowFrame.maxY - point.y
        )
        return NotchSurface(hasPhysicalNotch: hasPhysicalNotch, expansion: expansion)
            .path(in: rect).contains(local)
    }
}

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
        if expression != nil {
            model.startedAt = .now
        }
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

        let mode = controller.state.mode
        guard mode != .hidden else {
            if panel.isVisible && model.geometry != nil {
                beginExitAnimation()
            } else {
                hidePanel()
            }
            if controller.state.connection == .connected {
                scheduleTick(after: 1.0)
            }
            return
        }

        hideTimer?.invalidate()
        hideTimer = nil

        let pointer = NSEvent.mouseLocation
        guard let target = controller.update(screens: screens, pointer: pointer, mode: mode) else {
            hidePanel()
            return
        }
        var lockedGeometry = controller
        let targetScreen = screens.filter { $0.id == target.screenID }
        guard
            let compact = lockedGeometry.update(screens: targetScreen, pointer: pointer, mode: .compact),
            let expanded = lockedGeometry.update(screens: targetScreen, pointer: pointer, mode: .expanded)
        else { return }

        let geometry = NotchGeometry(compact: compact, expanded: expanded)
        let frame = expanded.frame
        let isInside = geometry.contains(pointer, in: frame, isExpanded: mode == .expanded)
        controller.setHovering(isInside, at: now)
        controller.tick(at: now)
        syncModel()

        let currentMode = controller.state.mode
        let shouldExpand = currentMode == .expanded

        if model.geometry != geometry {
            model.geometry = geometry
        }
        if panel.frame != frame {
            panel.setFrame(frame, display: true)
        }
        panel.ignoresMouseEvents = !geometry.contains(pointer, in: frame, isExpanded: shouldExpand)

        let wasHidden = !panel.isVisible
        if wasHidden {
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

        let nearPanel = frame.insetBy(dx: -120, dy: -120).contains(pointer)
        let interval: TimeInterval = nearPanel ? 1.0 / 30 : 0.1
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
