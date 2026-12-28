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
