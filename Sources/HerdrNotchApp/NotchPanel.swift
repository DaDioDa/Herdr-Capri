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
    @Published var agents: [PreviewAgent] = []
    @Published var layout: NotchLayout?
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
    private var geometry: NotchController
    private var mode = NotchMode.hidden
    private var pointerEnteredAt: TimeInterval?
    private var pointerLeftAt: TimeInterval?
    private var tickAt: TimeInterval?
    private var progress: CGFloat = 0
    private var expansion: CGFloat { progress * progress * (3 - 2 * progress) }
    private var timer: Timer?
    private var screens: [NotchScreen] = []
    var didDismissPreview: (() -> Void)?

    init(focusExecutor: any AgentFocusExecutor = MacOSHerdrFocusExecutor.make()) {
        self.geometry = NotchController(focusExecutor: focusExecutor)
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

    func showPreview(_ expression: Expression?) {
        timer?.invalidate()
        timer = nil
        pointerEnteredAt = nil
        pointerLeftAt = nil
        tickAt = nil
        progress = 0

        guard let expression else {
            mode = .hidden
            panel.alphaValue = 0
            panel.ignoresMouseEvents = true
            panel.orderOut(nil)
            model.agents = []
            model.layout = nil
            return
        }

        mode = .compact
        model.agents = [PreviewAgent(expression: expression, startedAt: .now)]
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
        if mode != .hidden {
            tick()
        }
    }

    private func expand() {
        guard mode == .compact else { return }
        mode = .expanded
        pointerLeftAt = nil
        tick()
    }

    private func focus(_ agent: PreviewAgent) {
        let target = NotchAgentTarget(address: agent.address, isDismissed: agent.isDismissed)
        mode = geometry.selectAgent(target, mode: mode)
        pointerEnteredAt = nil
        pointerLeftAt = nil
        tick()
    }

    private func dismiss(_ agent: PreviewAgent) {
        guard model.agents.contains(where: { $0.id == agent.id }) else { return }
        didDismissPreview?()
    }

    private func tick() {
        timer?.invalidate()
        timer = nil
        guard mode != .hidden else { return }

        let now = ProcessInfo.processInfo.systemUptime
        let pointer = NSEvent.mouseLocation
        guard let target = geometry.update(screens: screens, pointer: pointer, mode: mode) else {
            panel.ignoresMouseEvents = true
            panel.alphaValue = 0
            panel.orderOut(nil)
            model.layout = nil
            return
        }
        var lockedGeometry = geometry
        let targetScreen = screens.filter { $0.id == target.screenID }
        guard
            let compact = lockedGeometry.update(screens: targetScreen, pointer: pointer, mode: .compact),
            let expanded = lockedGeometry.update(screens: targetScreen, pointer: pointer, mode: .expanded)
        else { return }

        let frame = expanded.frame
        let priorLayout = NotchLayout(
            compact: compact, expanded: expanded, isExpanded: mode == .expanded, expansion: expansion)
        let isInside = priorLayout.contains(pointer, in: frame)
        updateHover(isInside: isInside, now: now)

        let elapsed = now - (tickAt ?? now)
        let step = elapsed / 0.18
        progress = mode == .expanded ? min(1, progress + step) : max(0, progress - step)
        tickAt = now
        let layout = NotchLayout(
            compact: compact, expanded: expanded, isExpanded: mode == .expanded, expansion: expansion)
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
        let isTransitioning = (mode == .expanded && expansion < 1) || (mode == .compact && expansion > 0)
        let interval: TimeInterval = isTransitioning ? 1.0 / 60 : (nearPanel ? 1.0 / 30 : 0.1)
        let timer = Timer(timeInterval: interval, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        self.timer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    private func updateHover(isInside: Bool, now: TimeInterval) {
        switch mode {
        case .hidden:
            break
        case .compact:
            if isInside {
                pointerEnteredAt = pointerEnteredAt ?? now
                if now - (pointerEnteredAt ?? now) >= 0.14 {
                    mode = .expanded
                    pointerLeftAt = nil
                }
            } else {
                pointerEnteredAt = nil
            }
        case .expanded:
            if isInside {
                pointerLeftAt = nil
            } else {
                pointerLeftAt = pointerLeftAt ?? now
                if now - (pointerLeftAt ?? now) >= 0.5 {
                    mode = .compact
                    pointerEnteredAt = nil
                }
            }
        }
    }
}
