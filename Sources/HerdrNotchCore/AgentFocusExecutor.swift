import Foundation

public protocol AgentFocusExecutor: Sendable {
    func focusAgent(at address: String)
}

public struct NotchAgentTarget: Equatable, Sendable {
    public let address: String
    public let isDismissed: Bool

    public init(address: String, isDismissed: Bool = false) {
        self.address = address
        self.isDismissed = isDismissed
    }
}

public struct HerdrFocusExecutor: AgentFocusExecutor, Sendable {
    public typealias OpenApplicationAction = @Sendable () async throws -> Void
    public typealias RunCommandAction = @Sendable (URL, [String]) async throws -> Void

    public static var defaultCLIURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".local/bin/herdr-app")
    }

    public static func runProcess(executableURL: URL, arguments: [String]) async throws {
        guard FileManager.default.isExecutableFile(atPath: executableURL.path) else {
            return
        }
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            let process = Process()
            process.executableURL = executableURL
            process.arguments = arguments
            process.standardInput = FileHandle.nullDevice
            process.standardOutput = FileHandle.nullDevice
            process.standardError = FileHandle.nullDevice
            process.terminationHandler = { _ in
                continuation.resume()
            }
            do {
                try process.run()
            } catch {
                process.terminationHandler = nil
                continuation.resume(throwing: error)
            }
        }
    }

    private let cliURL: URL
    private let openApplication: OpenApplicationAction
    private let runCommand: RunCommandAction

    public init(
        cliURL: URL = HerdrFocusExecutor.defaultCLIURL,
        openApplication: @escaping OpenApplicationAction,
        runCommand: @escaping RunCommandAction = HerdrFocusExecutor.runProcess
    ) {
        self.cliURL = cliURL
        self.openApplication = openApplication
        self.runCommand = runCommand
    }

    public func focusAgent(at address: String) {
        let cliURL = self.cliURL
        let openApplication = self.openApplication
        let runCommand = self.runCommand
        let arguments = ["do", "agent.focus", "--terminal", address]

        Task.detached(priority: .userInitiated) {
            try? await openApplication()
            try? await runCommand(cliURL, arguments)
        }
    }
}
