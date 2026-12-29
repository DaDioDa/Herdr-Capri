import CoreGraphics
import Foundation

public enum NotchMode: Equatable, Sendable {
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

private struct AgentStatusToken: Equatable, Hashable, Sendable {
    let status: AgentStatus
    let seq: Int
}

private struct FocusedDoneFlash: Equatable, Sendable {
    let agent: AgentSnapshot
    let expiresAt: TimeInterval
}

public struct NotchController: Sendable {
    private static let stalenessWindow: TimeInterval = 30.0
    private static let focusedDoneFlashDuration: TimeInterval = 1.0
    private static let hoverEnterDelay: TimeInterval = 0.14
    private static let hoverLeaveGrace: TimeInterval = 0.5
    private static let clockEpsilon: TimeInterval = 1e-9
    private static let previewAddressPrefix = "preview/"

    private var screenID: UInt32?
    private let focusExecutor: (any AgentFocusExecutor)?
    private var latestSnapshot: HerdrSnapshot?
    private var staleAt: TimeInterval?
    private var previousStatuses: [String: AgentStatus] = [:]
    private var focusedDoneFlashes: [String: FocusedDoneFlash] = [:]
    private var dismissedTokens: [String: AgentStatusToken] = [:]
    private var isUserExpanded = false
    private var isHovering = false
    private var hoverExpandAt: TimeInterval?
    private var hoverCollapseAt: TimeInterval?
    public private(set) var preview: AvatarExpression?
    public private(set) var state = NotchState()

    public init(focusExecutor: (any AgentFocusExecutor)? = nil) {
        self.focusExecutor = focusExecutor
    }

    public mutating func tick(at now: TimeInterval) {
        if let staleAt, hasElapsed(staleAt, at: now) {
            self.staleAt = nil
            latestSnapshot = nil
            previousStatuses = [:]
            focusedDoneFlashes = [:]
            dismissedTokens = [:]
            if preview == nil && !isHovering {
                isUserExpanded = false
                hoverExpandAt = nil
                hoverCollapseAt = nil
            }
        }
        focusedDoneFlashes = focusedDoneFlashes.filter { _, flash in
            !hasElapsed(flash.expiresAt, at: now)
        }
        if let expandAt = hoverExpandAt, hasElapsed(expandAt, at: now) {
            hoverExpandAt = nil
            if isHovering && (state.mode == .compact || state.mode == .hidden) {
                isUserExpanded = true
                hoverCollapseAt = nil
            }
        }
        if let collapseAt = hoverCollapseAt, hasElapsed(collapseAt, at: now) {
            hoverCollapseAt = nil
            if !isHovering {
                isUserExpanded = false
            }
        }
        recomputeState(at: now)
    }

    public mutating func expand(at now: TimeInterval) {
        guard state.mode == .compact || state.mode == .hidden else { return }
        isUserExpanded = true
        hoverExpandAt = nil
        hoverCollapseAt = nil
        recomputeState(at: now)
    }

    public mutating func collapse(at now: TimeInterval) {
        isUserExpanded = false
        hoverExpandAt = nil
        hoverCollapseAt = nil
        recomputeState(at: now)
    }

    public mutating func setHovering(_ hovering: Bool, at now: TimeInterval) {
        isHovering = hovering
        if hovering {
            hoverCollapseAt = nil
            if (state.mode == .compact || state.mode == .hidden) && hoverExpandAt == nil {
                hoverExpandAt = now + Self.hoverEnterDelay
            }
        } else {
            hoverExpandAt = nil
            if state.mode == .expanded && hoverCollapseAt == nil {
                hoverCollapseAt = now + Self.hoverLeaveGrace
            }
        }
        recomputeState(at: now)
    }

    public mutating func setPreview(_ expression: AvatarExpression?, at now: TimeInterval) {
        preview = expression
        isUserExpanded = false
        hoverExpandAt = nil
        hoverCollapseAt = nil
        recomputeState(at: now)
    }

    public mutating func dismiss(agentAddress: String, at now: TimeInterval) {
        if let preview, agentAddress == Self.previewAddress(for: preview) {
            setPreview(nil, at: now)
            return
        }
        let hadFlash = focusedDoneFlashes.removeValue(forKey: agentAddress) != nil
        guard let agent = latestSnapshot?.agents.first(where: { $0.address == agentAddress }) else {
            if hadFlash {
                recomputeState(at: now)
            }
            return
        }
        if agent.status == .blocked || agent.status == .done {
            dismissedTokens[agent.address] = AgentStatusToken(status: agent.status, seq: agent.seq)
            recomputeState(at: now)
        } else if hadFlash {
            recomputeState(at: now)
        }
    }

    public mutating func receive(_ snapshot: HerdrSnapshot, at now: TimeInterval) {
        let currentTokens = Dictionary(
            uniqueKeysWithValues: snapshot.agents.map {
                ($0.address, AgentStatusToken(status: $0.status, seq: $0.seq))
            }
        )
        dismissedTokens = dismissedTokens.filter { address, token in
            currentTokens[address] == token
        }

        let agentsByAddress = Dictionary(uniqueKeysWithValues: snapshot.agents.map { ($0.address, $0) })
        focusedDoneFlashes = focusedDoneFlashes.filter { address, flash in
            guard let agent = agentsByAddress[address] else { return false }
            return !hasElapsed(flash.expiresAt, at: now) && (agent.status == .done || agent.status == .idle)
        }

        if snapshot.window.active {
            for agent in snapshot.agents where isFocusedInHerdr(agent, snapshot: snapshot) {
                if previousStatuses[agent.address] == .working && (agent.status == .done || agent.status == .idle) {
                    focusedDoneFlashes[agent.address] = FocusedDoneFlash(
                        agent: agent.withStatus(.done),
                        expiresAt: now + Self.focusedDoneFlashDuration
                    )
                }
            }
        }

        previousStatuses = Dictionary(uniqueKeysWithValues: snapshot.agents.map { ($0.address, $0.status) })
        latestSnapshot = snapshot
        staleAt = now + Self.stalenessWindow
        recomputeState(at: now)
    }

    private static func previewAddress(for expression: AvatarExpression) -> String {
        "\(previewAddressPrefix)\(expression.rawValue)"
    }

    private static func isPreviewAddress(_ address: String) -> Bool {
        address.hasPrefix(previewAddressPrefix)
    }

    private func hasElapsed(_ deadline: TimeInterval, at now: TimeInterval) -> Bool {
        now + Self.clockEpsilon >= deadline
    }

    private static func previewAgent(for expression: AvatarExpression) -> PresentedAgent? {
        switch expression {
        case .blocked:
            PresentedAgent(
                address: previewAddress(for: expression),
                status: .blocked,
                since: nil,
                seq: 1,
                spaceName: "herdr-notch",
                tabName: "notch panel",
                programName: "claude",
                title: "notch panel",
                isDismissed: false
            )
        case .done:
            PresentedAgent(
                address: previewAddress(for: expression),
                status: .done,
                since: nil,
                seq: 1,
                spaceName: "herdr-core",
                tabName: "unit tests",
                programName: "codex",
                title: "unit tests",
                isDismissed: false
            )
        case .working:
            PresentedAgent(
                address: previewAddress(for: expression),
                status: .working,
                since: nil,
                seq: 1,
                spaceName: "docs-site",
                tabName: "update guide",
                programName: "claude",
                title: "update guide",
                isDismissed: false
            )
        case .idle:
            nil
        }
    }

    private func isDismissed(_ agent: AgentSnapshot) -> Bool {
        dismissedTokens[agent.address] == AgentStatusToken(status: agent.status, seq: agent.seq)
    }

    private func isFocusedInHerdr(_ agent: AgentSnapshot, snapshot: HerdrSnapshot) -> Bool {
        agent.focused
            || snapshot.focused.agent == agent.address
            || snapshot.focused.terminal == agent.address
    }

    private func isSuppressed(_ agent: AgentSnapshot, snapshot: HerdrSnapshot, at now: TimeInterval) -> Bool {
        guard agent.status == .done, snapshot.window.active, isFocusedInHerdr(agent, snapshot: snapshot) else {
            return false
        }
        if let flash = focusedDoneFlashes[agent.address], !hasElapsed(flash.expiresAt, at: now) {
            return false
        }
        return true
    }

    private mutating func recomputeState(at now: TimeInterval) {
        let connection: BridgeConnection = latestSnapshot == nil ? .disconnected : .connected
        if let preview {
            let agents = Self.previewAgent(for: preview).map { [$0] } ?? []
            state = NotchState(
                mode: isUserExpanded ? .expanded : .compact,
                connection: connection,
                avatar: preview,
                showsBlockedCue: preview == .blocked,
                agents: agents
            )
            return
        }

        guard let snapshot = latestSnapshot else {
            state = NotchState(
                mode: isUserExpanded ? .expanded : .hidden,
                connection: .disconnected,
                avatar: isUserExpanded ? .idle : nil
            )
            return
        }
        let activeSnapshots = snapshot.agents
            .compactMap { agent -> AgentSnapshot? in
                if agent.status != .idle {
                    return agent
                }
                if let flash = focusedDoneFlashes[agent.address], !hasElapsed(flash.expiresAt, at: now) {
                    return flash.agent
                }
                return nil
            }
            .sorted { lhs, rhs in
                if lhs.status.urgencyRank != rhs.status.urgencyRank {
                    return lhs.status.urgencyRank > rhs.status.urgencyRank
                }
                if lhs.seq != rhs.seq {
                    return lhs.seq > rhs.seq
                }
                let lhsSince = lhs.since ?? -.infinity
                let rhsSince = rhs.since ?? -.infinity
                if lhsSince != rhsSince {
                    return lhsSince > rhsSince
                }
                return lhs.address < rhs.address
            }
        let presented = activeSnapshots.map { agent in
            PresentedAgent(snapshot: agent, isDismissed: isDismissed(agent))
        }
        let alertable = activeSnapshots.filter {
            !isSuppressed($0, snapshot: snapshot, at: now) && !isDismissed($0)
        }
        let mode: NotchMode
        if isUserExpanded {
            mode = .expanded
        } else if alertable.isEmpty {
            mode = .hidden
        } else {
            mode = .compact
        }
        let avatar = alertable.first?.status.avatarExpression ?? (mode == .expanded ? .idle : nil)
        let criticalContextCount = alertable.count { agent in
            agent.contextUsage.map { ContextUsageLevel(percentage: $0) == .critical } ?? false
        }
        state = NotchState(
            mode: mode,
            connection: connection,
            avatar: avatar,
            showsBlockedCue: alertable.contains { $0.status == .blocked },
            criticalContextCount: criticalContextCount,
            agents: presented
        )
    }

    public func selectAgent(_ target: NotchAgentTarget, mode: NotchMode) -> NotchMode {
        guard !target.address.allSatisfy(\.isWhitespace) else {
            return mode
        }
        if !Self.isPreviewAddress(target.address) {
            focusExecutor?.focusAgent(at: target.address)
        }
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
        let hitRect: CGRect
        if mode == .hidden {
            let hiddenHitWidth = min(hasNotch ? notchWidth : 200, screen.frame.width)
            let hiddenHitHeight = min(topHeight, screen.frame.height)
            let hiddenHitX = min(
                max(center - hiddenHitWidth / 2, screen.frame.minX),
                screen.frame.maxX - hiddenHitWidth
            )
            hitRect = CGRect(
                x: hiddenHitX,
                y: screen.frame.maxY - hiddenHitHeight,
                width: hiddenHitWidth,
                height: hiddenHitHeight
            )
        } else {
            hitRect = frame
        }
        return NotchPresentation(
            screenID: screen.id,
            hasPhysicalNotch: hasNotch,
            frame: frame,
            hitRect: hitRect,
            notchWidth: notchWidth,
            topHeight: topHeight
        )
    }
}
