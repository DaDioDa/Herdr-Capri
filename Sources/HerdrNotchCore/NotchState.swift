import Foundation

public enum AgentStatus: String, Codable, Equatable, Hashable, Sendable, CaseIterable {
    case blocked
    case done
    case working
    case idle

    public var urgencyRank: Int {
        switch self {
        case .blocked: 3
        case .done: 2
        case .working: 1
        case .idle: 0
        }
    }

    public var avatarExpression: AvatarExpression? {
        switch self {
        case .blocked: .blocked
        case .done: .done
        case .working: .working
        case .idle: nil
        }
    }
}

public enum AvatarExpression: String, Codable, Equatable, Hashable, Sendable, CaseIterable {
    case blocked
    case done
    case working
    case idle
}

public enum ContextUsageLevel: Equatable, Hashable, Sendable {
    case normal
    case warning
    case critical

    public init(percentage: Int) {
        if percentage >= 20 {
            self = .critical
        } else if percentage >= 15 {
            self = .warning
        } else {
            self = .normal
        }
    }
}

public enum BridgeConnection: Equatable, Sendable {
    case disconnected
    case connected
}

public struct HerdrWindow: Codable, Equatable, Sendable {
    public let active: Bool
    public let visible: Bool

    public init(active: Bool, visible: Bool) {
        self.active = active
        self.visible = visible
    }
}

public struct HerdrFocus: Codable, Equatable, Sendable {
    public let agent: String?
    public let terminal: String?
    public let space: String?

    public init(agent: String? = nil, terminal: String? = nil, space: String? = nil) {
        self.agent = agent
        self.terminal = terminal
        self.space = space
    }
}

public struct AgentSnapshot: Codable, Equatable, Sendable {
    public let address: String
    public let status: AgentStatus
    public let since: Double?
    public let seq: Int
    public let spaceName: String
    public let tabName: String
    public let programName: String
    public let title: String
    public let focused: Bool
    public let contextUsage: Int?

    public init(
        address: String,
        status: AgentStatus,
        since: Double?,
        seq: Int,
        spaceName: String,
        tabName: String,
        programName: String,
        title: String,
        focused: Bool,
        contextUsage: Int? = nil
    ) {
        self.address = address
        self.status = status
        self.since = since
        self.seq = seq
        self.spaceName = spaceName
        self.tabName = tabName
        self.programName = programName
        self.title = title
        self.focused = focused
        self.contextUsage = contextUsage
    }

    public func withStatus(_ status: AgentStatus) -> AgentSnapshot {
        AgentSnapshot(
            address: address,
            status: status,
            since: since,
            seq: seq,
            spaceName: spaceName,
            tabName: tabName,
            programName: programName,
            title: title,
            focused: focused,
            contextUsage: contextUsage
        )
    }
}

public struct HerdrSnapshot: Codable, Equatable, Sendable {
    public let sentAt: Double
    public let window: HerdrWindow
    public let focused: HerdrFocus
    public let agents: [AgentSnapshot]

    public init(
        sentAt: Double,
        window: HerdrWindow,
        focused: HerdrFocus,
        agents: [AgentSnapshot]
    ) {
        self.sentAt = sentAt
        self.window = window
        self.focused = focused
        self.agents = agents
    }
}

public struct PresentedAgent: Equatable, Identifiable, Sendable {
    public let address: String
    public let status: AgentStatus
    public let since: Double?
    public let seq: Int
    public let spaceName: String
    public let tabName: String
    public let programName: String
    public let title: String
    public let isDismissed: Bool
    public let contextUsage: Int?

    public var id: String { address }
    public var isDismissible: Bool {
        (status == .blocked || status == .done) && !isDismissed
    }
    public var startedAt: Date? {
        since.map { Date(timeIntervalSince1970: $0 / 1000) }
    }

    public init(snapshot: AgentSnapshot, isDismissed: Bool) {
        self.init(
            address: snapshot.address,
            status: snapshot.status,
            since: snapshot.since,
            seq: snapshot.seq,
            spaceName: snapshot.spaceName,
            tabName: snapshot.tabName,
            programName: snapshot.programName,
            title: snapshot.title,
            isDismissed: isDismissed,
            contextUsage: snapshot.contextUsage
        )
    }

    public init(
        address: String,
        status: AgentStatus,
        since: Double?,
        seq: Int,
        spaceName: String,
        tabName: String,
        programName: String,
        title: String,
        isDismissed: Bool,
        contextUsage: Int? = nil
    ) {
        self.address = address
        self.status = status
        self.since = since
        self.seq = seq
        self.spaceName = spaceName
        self.tabName = tabName
        self.programName = programName
        self.title = title
        self.isDismissed = isDismissed
        self.contextUsage = contextUsage
    }
}

public struct NotchState: Equatable, Sendable {
    public let mode: NotchMode
    public let connection: BridgeConnection
    public let avatar: AvatarExpression?
    public let showsBlockedCue: Bool
    public let criticalContextCount: Int
    public let agents: [PresentedAgent]

    public var primaryAvatar: AvatarExpression? {
        avatar ?? agents.first?.status.avatarExpression
    }

    public func activeCount(for expression: AvatarExpression) -> Int {
        agents.count { !$0.isDismissed && $0.status.avatarExpression == expression }
    }

    public init(
        mode: NotchMode = .hidden,
        connection: BridgeConnection = .disconnected,
        avatar: AvatarExpression? = nil,
        showsBlockedCue: Bool = false,
        criticalContextCount: Int = 0,
        agents: [PresentedAgent] = []
    ) {
        self.mode = mode
        self.connection = connection
        self.avatar = avatar
        self.showsBlockedCue = showsBlockedCue
        self.criticalContextCount = criticalContextCount
        self.agents = agents
    }
}
