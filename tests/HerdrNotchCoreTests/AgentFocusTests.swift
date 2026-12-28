import Foundation
import HerdrNotchCore
import Testing

private final class RecordingFocusExecutor: AgentFocusExecutor, @unchecked Sendable {
    private let lock = NSLock()
    private var addresses: [String] = []

    var recordedAddresses: [String] {
        lock.withLock { addresses }
    }

    func focusAgent(at address: String) {
        lock.withLock {
            addresses.append(address)
        }
    }
}

struct AgentFocusTests {
    @Test func selectingActiveAgentDispatchesAddressAndCollapsesExpandedNotch() {
        let executor = RecordingFocusExecutor()
        let controller = NotchController(focusExecutor: executor)
        let target = NotchAgentTarget(address: "local/herdr-notch/term-42")

        let nextMode = controller.selectAgent(target, mode: .expanded)

        #expect(executor.recordedAddresses == ["local/herdr-notch/term-42"])
        #expect(nextMode == .compact)
    }

    @Test func selectingDimmedAgentStillDispatchesAddressAndCollapsesExpandedNotch() {
        let executor = RecordingFocusExecutor()
        let controller = NotchController(focusExecutor: executor)
        let target = NotchAgentTarget(address: "remote/herdr-core/term-9")

        let nextMode = controller.selectAgent(target, mode: .expanded)

        #expect(executor.recordedAddresses == ["remote/herdr-core/term-9"])
        #expect(nextMode == .compact)
    }

    @Test func selectingBlankAddressSkipsFocusDispatch() {
        let executor = RecordingFocusExecutor()
        let controller = NotchController(focusExecutor: executor)
        let target = NotchAgentTarget(address: "   ")

        let nextMode = controller.selectAgent(target, mode: .expanded)

        #expect(executor.recordedAddresses.isEmpty)
        #expect(nextMode == .expanded)
    }

    @Test func selectingPreviewAddressNeverDispatchesFocusCommand() {
        let executor = RecordingFocusExecutor()
        var controller = NotchController(focusExecutor: executor)
        controller.setPreview(.blocked, at: 0)
        controller.expand(at: 0)

        let previewAddress = controller.state.agents.first?.address ?? ""
        let nextMode = controller.selectAgent(NotchAgentTarget(address: previewAddress), mode: .expanded)

        #expect(previewAddress == "preview/blocked")
        #expect(executor.recordedAddresses.isEmpty)
        #expect(nextMode == .compact)
    }

    @Test func herdrFocusExecutorActivatesAppAndRunsFocusCLIAsynchronously() async {
        let cliURL = URL(fileURLWithPath: "/tmp/test-herdr-app")
        let gate = AsyncGate()
        let recorded = RecordedExecution()

        let executor = HerdrFocusExecutor(
            cliURL: cliURL,
            openApplication: {
                await gate.wait()
                recorded.recordAppActivation()
            },
            runCommand: { executable, arguments in
                recorded.recordCommand(executable: executable, arguments: arguments)
            }
        )

        executor.focusAgent(at: "local/herdr-notch/term-42")
        #expect(recorded.activationCount == 0)

        gate.open()
        await recorded.waitForCommand()

        #expect(recorded.activationCount == 1)
        #expect(recorded.lastExecutable == cliURL)
        #expect(recorded.lastArguments == ["do", "agent.focus", "--terminal", "local/herdr-notch/term-42"])
    }

    @Test func herdrFocusExecutorContinuesToCLIWhenAppActivationFails() async {
        enum StubError: Error { case appUnavailable }
        let cliURL = URL(fileURLWithPath: "/tmp/test-herdr-app")
        let recorded = RecordedExecution()

        let executor = HerdrFocusExecutor(
            cliURL: cliURL,
            openApplication: {
                throw StubError.appUnavailable
            },
            runCommand: { executable, arguments in
                recorded.recordCommand(executable: executable, arguments: arguments)
            }
        )

        executor.focusAgent(at: "local/herdr-notch/term-7")
        await recorded.waitForCommand()

        #expect(recorded.lastExecutable == cliURL)
        #expect(recorded.lastArguments == ["do", "agent.focus", "--terminal", "local/herdr-notch/term-7"])
    }

    @Test func herdrFocusExecutorHandlesMissingCLIBinaryWithoutCrashing() async {
        let missingCLI = URL(fileURLWithPath: "/nonexistent/herdr-notch/herdr-app")
        let finished = AsyncGate()

        let executor = HerdrFocusExecutor(
            cliURL: missingCLI,
            openApplication: {},
            runCommand: { executable, arguments in
                defer { finished.open() }
                try await HerdrFocusExecutor.runProcess(executableURL: executable, arguments: arguments)
            }
        )

        executor.focusAgent(at: "local/herdr-notch/term-99")
        await finished.wait()
    }
}

private final class AsyncGate: @unchecked Sendable {
    private let lock = NSLock()
    private var isOpen = false
    private var waiters: [CheckedContinuation<Void, Never>] = []

    func wait() async {
        await withCheckedContinuation { cont in
            let shouldResume = lock.withLock { () -> Bool in
                if isOpen {
                    return true
                }
                waiters.append(cont)
                return false
            }
            if shouldResume {
                cont.resume()
            }
        }
    }

    func open() {
        let pending = lock.withLock { () -> [CheckedContinuation<Void, Never>] in
            isOpen = true
            let current = waiters
            waiters.removeAll()
            return current
        }
        for waiter in pending {
            waiter.resume()
        }
    }
}

private final class RecordedExecution: @unchecked Sendable {
    private let lock = NSLock()
    private var activations = 0
    private var executable: URL?
    private var arguments: [String]?
    private var continuation: CheckedContinuation<Void, Never>?

    var activationCount: Int {
        lock.withLock { activations }
    }

    var lastExecutable: URL? {
        lock.withLock { executable }
    }

    var lastArguments: [String]? {
        lock.withLock { arguments }
    }

    func recordAppActivation() {
        lock.withLock {
            activations += 1
        }
    }

    func recordCommand(executable: URL, arguments: [String]) {
        let pending: CheckedContinuation<Void, Never>? = lock.withLock {
            self.executable = executable
            self.arguments = arguments
            let next = continuation
            continuation = nil
            return next
        }
        pending?.resume()
    }

    func waitForCommand() async {
        await withCheckedContinuation { cont in
            let alreadyDone = lock.withLock { () -> Bool in
                if arguments != nil {
                    return true
                }
                continuation = cont
                return false
            }
            if alreadyDone {
                cont.resume()
            }
        }
    }
}
