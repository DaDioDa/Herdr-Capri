import Foundation

public enum LaunchAtLoginStatus: Equatable, Sendable {
    case notRegistered
    case enabled
    case requiresApproval
    case notFound
}

public protocol LaunchAtLoginService: Sendable {
    var status: LaunchAtLoginStatus { get }
    func register() throws
    func unregister() throws
}

public struct LaunchAtLoginController: Sendable {
    private let service: any LaunchAtLoginService

    public init(service: any LaunchAtLoginService) {
        self.service = service
    }

    public var status: LaunchAtLoginStatus {
        service.status
    }

    public var isEnabled: Bool {
        status == .enabled
    }

    public var menuBarTitle: String {
        switch status {
        case .requiresApproval:
            "Launch at Login (Approval Needed)"
        case .notRegistered, .enabled, .notFound:
            "Launch at Login"
        }
    }

    @discardableResult
    public func toggle() -> LaunchAtLoginStatus {
        switch service.status {
        case .enabled:
            try? service.unregister()
        case .notRegistered, .requiresApproval, .notFound:
            try? service.register()
        }
        return service.status
    }
}

public struct NotchAudioPreference: Equatable, Sendable {
    public static let `default` = NotchAudioPreference(isEnabled: false)

    public let isEnabled: Bool

    public init(isEnabled: Bool = false) {
        self.isEnabled = isEnabled
    }

    public var menuBarTitle: String {
        isEnabled ? "Notification Sound: On" : "Notification Sound: Off (Handled by Herdr)"
    }
}
