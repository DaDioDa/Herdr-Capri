import CoreGraphics

public enum NotchMode: Sendable {
    case hidden
    case compact
    case expanded
}

public struct NotchScreen: Sendable {
    public let id: UInt32
    public let frame: CGRect
    public let menuBarHeight: CGFloat
    public let topSafeAreaInset: CGFloat
    public let auxiliaryTopLeftArea: CGRect?
    public let auxiliaryTopRightArea: CGRect?

    public init(
        id: UInt32,
        frame: CGRect,
        menuBarHeight: CGFloat,
        topSafeAreaInset: CGFloat = 0,
        auxiliaryTopLeftArea: CGRect? = nil,
        auxiliaryTopRightArea: CGRect? = nil
    ) {
        self.id = id
        self.frame = frame
        self.menuBarHeight = menuBarHeight
        self.topSafeAreaInset = topSafeAreaInset
        self.auxiliaryTopLeftArea = auxiliaryTopLeftArea
        self.auxiliaryTopRightArea = auxiliaryTopRightArea
    }
}

public struct NotchPresentation: Equatable, Sendable {
    public let screenID: UInt32
    public let hasPhysicalNotch: Bool
    public let frame: CGRect
    public let hitRect: CGRect
    public let notchWidth: CGFloat
    public let topHeight: CGFloat
}

public struct NotchController: Sendable {
    private var screenID: UInt32?
    private let focusExecutor: (any AgentFocusExecutor)?

    public init(focusExecutor: (any AgentFocusExecutor)? = nil) {
        self.focusExecutor = focusExecutor
    }

    public func selectAgent(_ target: NotchAgentTarget, mode: NotchMode) -> NotchMode {
        guard !target.address.allSatisfy(\.isWhitespace) else {
            return mode
        }
        focusExecutor?.focusAgent(at: target.address)
        return mode == .expanded ? .compact : mode
    }

    public mutating func update(
        screens: [NotchScreen],
        pointer: CGPoint,
        mode: NotchMode
    ) -> NotchPresentation? {
        let previous = screens.first { $0.id == screenID }
        let pointed =
            screens.first { $0.frame.contains(pointer) }
            ?? screens.first {
                pointer.x >= $0.frame.minX && pointer.x <= $0.frame.maxX
                    && pointer.y >= $0.frame.minY && pointer.y <= $0.frame.maxY
            }
        let fallback = screens.first { $0.topSafeAreaInset > 0 } ?? screens.first
        let preferred = mode == .expanded ? previous : pointed
        guard let screen = preferred ?? pointed ?? previous ?? fallback else {
            screenID = nil
            return nil
        }
        screenID = screen.id

        let hasNotch = screen.topSafeAreaInset > 0
        let notchWidth: CGFloat
        let center: CGFloat
        if hasNotch,
            let leftEdge = screen.auxiliaryTopLeftArea?.maxX,
            let rightEdge = screen.auxiliaryTopRightArea?.minX,
            leftEdge < rightEdge
        {
            notchWidth = rightEdge - leftEdge
            center = (leftEdge + rightEdge) / 2
        } else {
            notchWidth = hasNotch ? 200 : 0
            center = screen.frame.midX
        }
        let topHeight = hasNotch ? screen.topSafeAreaInset : screen.menuBarHeight
        let compactWidth = notchWidth + 144
        let size: CGSize
        switch mode {
        case .hidden:
            size = CGSize(width: notchWidth, height: hasNotch ? topHeight : 0)
        case .compact:
            size = CGSize(width: compactWidth, height: topHeight)
        case .expanded:
            size = CGSize(width: max(424, compactWidth), height: topHeight + 116)
        }

        let clampedWidth = min(size.width, screen.frame.width)
        let clampedHeight = min(size.height, screen.frame.height)
        let clampedX = min(
            max(center - clampedWidth / 2, screen.frame.minX),
            screen.frame.maxX - clampedWidth
        )
        let frame = CGRect(
            x: clampedX,
            y: screen.frame.maxY - clampedHeight,
            width: clampedWidth,
            height: clampedHeight
        )
        return NotchPresentation(
            screenID: screen.id,
            hasPhysicalNotch: hasNotch,
            frame: frame,
            hitRect: mode == .hidden ? .null : frame,
            notchWidth: notchWidth,
            topHeight: topHeight
        )
    }
}
