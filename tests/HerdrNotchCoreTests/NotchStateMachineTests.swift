import Foundation
import HerdrNotchCore
import Testing

struct NotchStateMachineTests {
    @Test func activeAgentsExcludeIdleAndSortByUrgencySeqThenSince() {
        var controller = NotchController()
        let snapshot = HerdrSnapshot(
            sentAt: 1000,
            window: HerdrWindow(active: false, visible: true),
            focused: HerdrFocus(),
            agents: [
                AgentSnapshot(
                    address: "a-idle",
                    status: .idle,
                    since: 900,
                    seq: 99,
                    spaceName: "idle-space",
                    tabName: "tab",
                    programName: "claude",
                    title: "idle",
                    focused: false
                ),
                AgentSnapshot(
                    address: "a-working",
                    status: .working,
                    since: 500,
                    seq: 10,
                    spaceName: "docs",
                    tabName: "tab",
                    programName: "claude",
                    title: "work",
                    focused: false
                ),
                AgentSnapshot(
                    address: "a-done-older-since",
                    status: .done,
                    since: 300,
                    seq: 5,
                    spaceName: "core",
                    tabName: "tab",
                    programName: "codex",
                    title: "done1",
                    focused: false
                ),
                AgentSnapshot(
                    address: "a-done-newer-since",
                    status: .done,
                    since: 400,
                    seq: 5,
                    spaceName: "core-2",
                    tabName: "tab",
                    programName: "codex",
                    title: "done2",
                    focused: false
                ),
                AgentSnapshot(
                    address: "a-blocked-low-seq",
                    status: .blocked,
                    since: 999,
                    seq: 2,
                    spaceName: "notch",
                    tabName: "tab",
                    programName: "claude",
                    title: "b1",
                    focused: false
                ),
                AgentSnapshot(
                    address: "a-blocked-high-seq",
                    status: .blocked,
                    since: 100,
                    seq: 8,
                    spaceName: "notch-2",
                    tabName: "tab",
                    programName: "claude",
                    title: "b2",
                    focused: false
                )
            ]
        )

        controller.receive(snapshot, at: 10)

        #expect(
            controller.state.agents.map(\.address) == [
                "a-blocked-high-seq",
                "a-blocked-low-seq",
                "a-done-newer-since",
                "a-done-older-since",
                "a-working"
            ]
        )
        #expect(controller.state.avatar == .blocked)
    }

    @Test func blockedAgentHoldsNotchPersistentlyWithCueUntilResolvedInHerdr() {
        var controller = NotchController()
        let blocked = HerdrSnapshot(
            sentAt: 1000,
            window: HerdrWindow(active: false, visible: true),
            focused: HerdrFocus(),
            agents: [
                AgentSnapshot(
                    address: "a1",
                    status: .blocked,
                    since: 1000,
                    seq: 1,
                    spaceName: "herdr-notch",
                    tabName: "tab",
                    programName: "claude",
                    title: "waiting",
                    focused: false
                )
            ]
        )

        controller.receive(blocked, at: 0)
        #expect(controller.state.mode == .compact)
        #expect(controller.state.showsBlockedCue == true)
        #expect(controller.state.avatar == .blocked)

        controller.tick(at: 10)
        controller.receive(blocked, at: 10)
        controller.tick(at: 20)
        #expect(controller.state.mode == .compact)
        #expect(controller.state.showsBlockedCue == true)

        let resolvedWorking = HerdrSnapshot(
            sentAt: 21000,
            window: HerdrWindow(active: false, visible: true),
            focused: HerdrFocus(),
            agents: [
                AgentSnapshot(
                    address: "a1",
                    status: .working,
                    since: 21000,
                    seq: 2,
                    spaceName: "herdr-notch",
                    tabName: "tab",
                    programName: "claude",
                    title: "running",
                    focused: false
                )
            ]
        )
        controller.receive(resolvedWorking, at: 21)
        #expect(controller.state.mode == .compact)
        #expect(controller.state.showsBlockedCue == false)
        #expect(controller.state.avatar == .working)

        let resolvedIdle = HerdrSnapshot(
            sentAt: 25000,
            window: HerdrWindow(active: false, visible: true),
            focused: HerdrFocus(),
            agents: [
                AgentSnapshot(
                    address: "a1",
                    status: .idle,
                    since: 25000,
                    seq: 3,
                    spaceName: "herdr-notch",
                    tabName: "tab",
                    programName: "claude",
                    title: "idle",
                    focused: false
                )
            ]
        )
        controller.receive(resolvedIdle, at: 25)
        #expect(controller.state.mode == .hidden)
        #expect(controller.state.showsBlockedCue == false)
        #expect(controller.state.avatar == nil)
        #expect(controller.state.agents.isEmpty)
    }

    @Test func doneTransitionOutsideHerdrStaysCompactUntilHovered() {
        var controller = NotchController()
        let working = HerdrSnapshot(
            sentAt: 1000,
            window: HerdrWindow(active: false, visible: true),
            focused: HerdrFocus(),
            agents: [
                AgentSnapshot(
                    address: "a1",
                    status: .working,
                    since: 1000,
                    seq: 1,
                    spaceName: "herdr-core",
                    tabName: "tab",
                    programName: "codex",
                    title: "tests",
                    focused: false
                )
            ]
        )
        controller.receive(working, at: 1)
        #expect(controller.state.mode == .compact)
        #expect(controller.state.avatar == .working)

        let done = HerdrSnapshot(
            sentAt: 10000,
            window: HerdrWindow(active: false, visible: true),
            focused: HerdrFocus(),
            agents: [
                AgentSnapshot(
                    address: "a1",
                    status: .done,
                    since: 10000,
                    seq: 2,
                    spaceName: "herdr-core",
                    tabName: "tab",
                    programName: "codex",
                    title: "tests",
                    focused: false
                )
            ]
        )
        controller.receive(done, at: 10)
        #expect(controller.state.mode == .compact)
        #expect(controller.state.avatar == .done)
        #expect(controller.state.agents.count == 1)

        controller.setHovering(true, at: 11)
        controller.tick(at: 11.2)
        #expect(controller.state.mode == .expanded)
        #expect(controller.state.avatar == .done)
    }

    @Test func focusedBlockedAgentStaysVisibleUntilResolvedInHerdr() {
        var controller = NotchController()
        let focusedBlocked = HerdrSnapshot(
            sentAt: 1000,
            window: HerdrWindow(active: true, visible: true),
            focused: HerdrFocus(agent: "a1", terminal: "a1", space: "herdr-notch"),
            agents: [
                AgentSnapshot(
                    address: "a1",
                    status: .blocked,
                    since: 1000,
                    seq: 1,
                    spaceName: "herdr-notch",
                    tabName: "tab",
                    programName: "claude",
                    title: "waiting",
                    focused: true
                )
            ]
        )

        controller.receive(focusedBlocked, at: 1)

        #expect(controller.state.mode == .compact)
        #expect(controller.state.showsBlockedCue == true)
        #expect(controller.state.avatar == .blocked)

        let resolvedIdle = HerdrSnapshot(
            sentAt: 2000,
            window: HerdrWindow(active: true, visible: true),
            focused: HerdrFocus(agent: "a1", terminal: "a1", space: "herdr-notch"),
            agents: [
                AgentSnapshot(
                    address: "a1",
                    status: .idle,
                    since: 2000,
                    seq: 2,
                    spaceName: "herdr-notch",
                    tabName: "tab",
                    programName: "claude",
                    title: "resolved",
                    focused: true
                )
            ]
        )
        controller.receive(resolvedIdle, at: 2)

        #expect(controller.state.mode == .hidden)
        #expect(controller.state.showsBlockedCue == false)
        #expect(controller.state.avatar == nil)
    }

    @Test func focusedAgentFinishingShowsDoneForOneSecondThenHides() {
        var controller = NotchController()
        let focusedWorking = HerdrSnapshot(
            sentAt: 1000,
            window: HerdrWindow(active: true, visible: true),
            focused: HerdrFocus(agent: "a1", terminal: "a1", space: "herdr-notch"),
            agents: [
                AgentSnapshot(
                    address: "a1",
                    status: .working,
                    since: 1000,
                    seq: 1,
                    spaceName: "herdr-notch",
                    tabName: "tab",
                    programName: "claude",
                    title: "building",
                    focused: true
                )
            ]
        )
        controller.receive(focusedWorking, at: 1)
        #expect(controller.state.mode == .compact)
        #expect(controller.state.avatar == .working)

        let focusedIdle = HerdrSnapshot(
            sentAt: 5000,
            window: HerdrWindow(active: true, visible: true),
            focused: HerdrFocus(agent: "a1", terminal: "a1", space: "herdr-notch"),
            agents: [
                AgentSnapshot(
                    address: "a1",
                    status: .idle,
                    since: 5000,
                    seq: 2,
                    spaceName: "herdr-notch",
                    tabName: "tab",
                    programName: "claude",
                    title: "finished",
                    focused: true
                )
            ]
        )
        controller.receive(focusedIdle, at: 5)
        #expect(controller.state.mode == .compact)
        #expect(controller.state.avatar == .done)

        controller.tick(at: 5.9)
        #expect(controller.state.mode == .compact)
        #expect(controller.state.avatar == .done)

        controller.tick(at: 6.0)
        #expect(controller.state.mode == .hidden)
        #expect(controller.state.avatar == nil)
    }

    @Test func frontmostHerdrOnDifferentSpaceUpdatesCompactQuietlyWithoutExpanding() {
        var controller = NotchController()
        let doneInOtherSpace = HerdrSnapshot(
            sentAt: 1000,
            window: HerdrWindow(active: true, visible: true),
            focused: HerdrFocus(agent: "other", terminal: "other", space: "other-space"),
            agents: [
                AgentSnapshot(
                    address: "a1",
                    status: .done,
                    since: 1000,
                    seq: 2,
                    spaceName: "herdr-core",
                    tabName: "tab",
                    programName: "codex",
                    title: "tests",
                    focused: false
                )
            ]
        )

        controller.receive(doneInOtherSpace, at: 5)

        #expect(controller.state.mode == .compact)
        #expect(controller.state.avatar == .done)
        #expect(controller.state.agents.map(\.address) == ["a1"])
    }

    @Test func dismissalReleasesHoldKeepsDimmedRowAndReAlertsAfterStatusTransition() {
        var controller = NotchController()
        let initial = HerdrSnapshot(
            sentAt: 1000,
            window: HerdrWindow(active: false, visible: true),
            focused: HerdrFocus(),
            agents: [
                AgentSnapshot(
                    address: "a1",
                    status: .blocked,
                    since: 1000,
                    seq: 1,
                    spaceName: "herdr-notch",
                    tabName: "tab",
                    programName: "claude",
                    title: "waiting",
                    focused: false
                ),
                AgentSnapshot(
                    address: "a2",
                    status: .working,
                    since: 900,
                    seq: 1,
                    spaceName: "docs",
                    tabName: "tab",
                    programName: "claude",
                    title: "writing",
                    focused: false
                )
            ]
        )
        controller.receive(initial, at: 1)
        #expect(controller.state.showsBlockedCue == true)
        #expect(controller.state.avatar == .blocked)

        controller.dismiss(agentAddress: "a1", at: 2)

        let dismissedRow = controller.state.agents.first { $0.address == "a1" }
        #expect(dismissedRow?.isDismissed == true)
        #expect(dismissedRow?.isDismissible == false)
        #expect(controller.state.showsBlockedCue == false)
        #expect(controller.state.avatar == .working)
        #expect(controller.state.mode == .compact)

        let onlyDismissedBlocked = HerdrSnapshot(
            sentAt: 3000,
            window: HerdrWindow(active: false, visible: true),
            focused: HerdrFocus(),
            agents: [initial.agents[0]]
        )
        controller.receive(onlyDismissedBlocked, at: 3)
        #expect(controller.state.mode == .hidden)
        #expect(controller.state.avatar == nil)
        #expect(controller.state.showsBlockedCue == false)
        #expect(controller.state.agents.first?.isDismissed == true)

        let resumedWorking = HerdrSnapshot(
            sentAt: 4000,
            window: HerdrWindow(active: false, visible: true),
            focused: HerdrFocus(),
            agents: [
                AgentSnapshot(
                    address: "a1",
                    status: .working,
                    since: 4000,
                    seq: 2,
                    spaceName: "herdr-notch",
                    tabName: "tab",
                    programName: "claude",
                    title: "running",
                    focused: false
                )
            ]
        )
        controller.receive(resumedWorking, at: 4)
        #expect(controller.state.mode == .compact)
        #expect(controller.state.avatar == .working)

        let reBlocked = HerdrSnapshot(
            sentAt: 5000,
            window: HerdrWindow(active: false, visible: true),
            focused: HerdrFocus(),
            agents: [
                AgentSnapshot(
                    address: "a1",
                    status: .blocked,
                    since: 5000,
                    seq: 3,
                    spaceName: "herdr-notch",
                    tabName: "tab",
                    programName: "claude",
                    title: "waiting again",
                    focused: false
                )
            ]
        )
        controller.receive(reBlocked, at: 5)
        #expect(controller.state.mode == .compact)
        #expect(controller.state.showsBlockedCue == true)
        #expect(controller.state.avatar == .blocked)
        #expect(controller.state.agents.first?.isDismissed == false)
    }

    @Test func dismissingDoneAgentStepsDownToHidden() {
        var controller = NotchController()
        let done = HerdrSnapshot(
            sentAt: 10000,
            window: HerdrWindow(active: false, visible: true),
            focused: HerdrFocus(),
            agents: [
                AgentSnapshot(
                    address: "a1",
                    status: .done,
                    since: 10000,
                    seq: 2,
                    spaceName: "herdr-core",
                    tabName: "tab",
                    programName: "codex",
                    title: "tests",
                    focused: false
                )
            ]
        )
        controller.receive(done, at: 10)
        #expect(controller.state.mode == .compact)

        controller.dismiss(agentAddress: "a1", at: 11)
        #expect(controller.state.mode == .hidden)
        #expect(controller.state.avatar == nil)
        #expect(controller.state.agents.first?.isDismissed == true)
    }

    @Test func staleHeartbeatDisconnectsAndClearsAgentsBackToHidden() {
        var controller = NotchController()
        let blocked = HerdrSnapshot(
            sentAt: 1000,
            window: HerdrWindow(active: false, visible: true),
            focused: HerdrFocus(),
            agents: [
                AgentSnapshot(
                    address: "a1",
                    status: .blocked,
                    since: 1000,
                    seq: 1,
                    spaceName: "herdr-notch",
                    tabName: "tab",
                    programName: "claude",
                    title: "waiting",
                    focused: false
                )
            ]
        )

        controller.receive(blocked, at: 10)
        #expect(controller.state.connection == .connected)
        #expect(controller.state.mode == .compact)

        controller.tick(at: 39.9)
        #expect(controller.state.connection == .connected)
        #expect(controller.state.mode == .compact)

        controller.tick(at: 40.0)
        #expect(controller.state.connection == .disconnected)
        #expect(controller.state.mode == .hidden)
        #expect(controller.state.avatar == nil)
        #expect(controller.state.showsBlockedCue == false)
        #expect(controller.state.agents.isEmpty)
    }

    @Test func hoverAndExpandKeepDimmedRowsVisibleUntilLeaveGracePeriodExpires() {
        var controller = NotchController()
        let blocked = HerdrSnapshot(
            sentAt: 1000,
            window: HerdrWindow(active: false, visible: true),
            focused: HerdrFocus(),
            agents: [
                AgentSnapshot(
                    address: "a1",
                    status: .blocked,
                    since: 1000,
                    seq: 1,
                    spaceName: "herdr-notch",
                    tabName: "tab",
                    programName: "claude",
                    title: "waiting",
                    focused: false
                )
            ]
        )

        controller.receive(blocked, at: 0)
        controller.setHovering(true, at: 1.0)
        controller.tick(at: 1.13)
        #expect(controller.state.mode == .compact)

        controller.tick(at: 1.14)
        #expect(controller.state.mode == .expanded)

        controller.dismiss(agentAddress: "a1", at: 2.0)
        #expect(controller.state.mode == .expanded)
        #expect(controller.state.agents.first?.isDismissed == true)

        controller.setHovering(false, at: 2.5)
        controller.tick(at: 2.99)
        #expect(controller.state.mode == .expanded)

        controller.tick(at: 3.0)
        #expect(controller.state.mode == .hidden)
    }

    @Test func previewInjectsSyntheticAgentAndCanBeDismissed() {
        var controller = NotchController()

        controller.setPreview(.blocked, at: 5)
        #expect(controller.state.mode == .compact)
        #expect(controller.state.avatar == .blocked)
        #expect(controller.state.showsBlockedCue == true)
        #expect(controller.state.agents.count == 1)

        controller.expand(at: 6)
        #expect(controller.state.mode == .expanded)

        let previewAddress = controller.state.agents[0].address
        controller.dismiss(agentAddress: previewAddress, at: 7)
        #expect(controller.state.mode == .hidden)
        #expect(controller.state.avatar == nil)
        #expect(controller.state.agents.isEmpty)
    }

    @Test func hoveringHiddenWhenDisconnectedExpandsWithIdleAvatarAndCollapsesOnLeave() {
        var controller = NotchController()

        controller.setHovering(true, at: 1.0)
        controller.tick(at: 1.13)
        #expect(controller.state.mode == .hidden)
        #expect(controller.state.avatar == nil)

        controller.tick(at: 1.14)
        #expect(controller.state.mode == .expanded)
        #expect(controller.state.connection == .disconnected)
        #expect(controller.state.avatar == .idle)
        #expect(controller.state.agents.isEmpty)

        controller.setHovering(false, at: 2.0)
        controller.tick(at: 2.49)
        #expect(controller.state.mode == .expanded)

        controller.tick(at: 2.5)
        #expect(controller.state.mode == .hidden)
        #expect(controller.state.avatar == nil)
    }

    @Test func hoveringHiddenWhenAllAgentsIdleExpandsAndTransitionsToActiveAgent() {
        var controller = NotchController()
        let idleSnapshot = HerdrSnapshot(
            sentAt: 1000,
            window: HerdrWindow(active: false, visible: true),
            focused: HerdrFocus(),
            agents: [
                AgentSnapshot(
                    address: "a1",
                    status: .idle,
                    since: 1000,
                    seq: 1,
                    spaceName: "herdr-notch",
                    tabName: "tab",
                    programName: "claude",
                    title: "idle",
                    focused: false
                )
            ]
        )
        controller.receive(idleSnapshot, at: 1.0)
        #expect(controller.state.mode == .hidden)

        controller.setHovering(true, at: 2.0)
        controller.tick(at: 2.14)
        #expect(controller.state.mode == .expanded)
        #expect(controller.state.connection == .connected)
        #expect(controller.state.avatar == .idle)
        #expect(controller.state.agents.isEmpty)

        let workingSnapshot = HerdrSnapshot(
            sentAt: 3000,
            window: HerdrWindow(active: false, visible: true),
            focused: HerdrFocus(),
            agents: [idleSnapshot.agents[0].withStatus(.working)]
        )
        controller.receive(workingSnapshot, at: 3.0)
        #expect(controller.state.mode == .expanded)
        #expect(controller.state.avatar == .working)
        #expect(controller.state.agents.count == 1)

        controller.setHovering(false, at: 4.0)
        controller.tick(at: 4.5)
        #expect(controller.state.mode == .compact)
        #expect(controller.state.avatar == .working)
    }

    @Test func hoveringHiddenWhenAllAgentsDismissedShowsIdleAvatarAndDimmedRows() {
        var controller = NotchController()
        let blocked = HerdrSnapshot(
            sentAt: 1000,
            window: HerdrWindow(active: false, visible: true),
            focused: HerdrFocus(),
            agents: [
                AgentSnapshot(
                    address: "a1",
                    status: .blocked,
                    since: 1000,
                    seq: 1,
                    spaceName: "herdr-notch",
                    tabName: "tab",
                    programName: "claude",
                    title: "waiting",
                    focused: false
                )
            ]
        )
        controller.receive(blocked, at: 1.0)
        controller.dismiss(agentAddress: "a1", at: 2.0)
        #expect(controller.state.mode == .hidden)

        controller.setHovering(true, at: 3.0)
        controller.tick(at: 3.14)
        #expect(controller.state.mode == .expanded)
        #expect(controller.state.avatar == .idle)
        #expect(controller.state.primaryAvatar == .idle)
        #expect(controller.state.agents.count == 1)
        #expect(controller.state.agents[0].isDismissed == true)
    }

    @Test func previewIdleStartsCompactWithEmptyAgentsAndExpands() {
        var controller = NotchController()

        controller.setPreview(.idle, at: 1.0)
        #expect(controller.state.mode == .compact)
        #expect(controller.state.avatar == .idle)
        #expect(controller.state.agents.isEmpty)

        controller.expand(at: 2.0)
        #expect(controller.state.mode == .expanded)
        #expect(controller.state.avatar == .idle)
        #expect(controller.state.agents.isEmpty)
    }

    @Test func criticalContextCountTracksAlertableAgentsAtOrAboveTwentyPercent() {
        var controller = NotchController()
        let mixed = HerdrSnapshot(
            sentAt: 1000,
            window: HerdrWindow(active: true, visible: true),
            focused: HerdrFocus(agent: "a-focused-done", terminal: "a-focused-done", space: "sp"),
            agents: [
                AgentSnapshot(
                    address: "a-working-critical",
                    status: .working,
                    since: 1000,
                    seq: 1,
                    spaceName: "notch",
                    tabName: "work",
                    programName: "claude",
                    title: "work",
                    focused: false,
                    contextUsage: 20
                ),
                AgentSnapshot(
                    address: "a-blocked-critical",
                    status: .blocked,
                    since: 1000,
                    seq: 2,
                    spaceName: "notch",
                    tabName: "block",
                    programName: "codex",
                    title: "block",
                    focused: false,
                    contextUsage: 34
                ),
                AgentSnapshot(
                    address: "a-working-warning",
                    status: .working,
                    since: 1000,
                    seq: 3,
                    spaceName: "notch",
                    tabName: "warn",
                    programName: "agy",
                    title: "warn",
                    focused: false,
                    contextUsage: 19
                ),
                AgentSnapshot(
                    address: "a-focused-done",
                    status: .done,
                    since: 1000,
                    seq: 4,
                    spaceName: "notch",
                    tabName: "done",
                    programName: "claude",
                    title: "done",
                    focused: true,
                    contextUsage: 45
                ),
                AgentSnapshot(
                    address: "a-idle-critical",
                    status: .idle,
                    since: 1000,
                    seq: 5,
                    spaceName: "notch",
                    tabName: "idle",
                    programName: "claude",
                    title: "idle",
                    focused: false,
                    contextUsage: 80
                )
            ]
        )

        controller.receive(mixed, at: 1.0)
        #expect(controller.state.mode == .compact)
        #expect(controller.state.criticalContextCount == 2)

        controller.dismiss(agentAddress: "a-blocked-critical", at: 2.0)
        #expect(controller.state.criticalContextCount == 1)

        let onlyIdleAndDismissed = HerdrSnapshot(
            sentAt: 3000,
            window: HerdrWindow(active: false, visible: true),
            focused: HerdrFocus(),
            agents: [
                AgentSnapshot(
                    address: "a-blocked-critical",
                    status: .blocked,
                    since: 1000,
                    seq: 2,
                    spaceName: "notch",
                    tabName: "block",
                    programName: "codex",
                    title: "block",
                    focused: false,
                    contextUsage: 34
                ),
                AgentSnapshot(
                    address: "a-idle-critical",
                    status: .idle,
                    since: 1000,
                    seq: 5,
                    spaceName: "notch",
                    tabName: "idle",
                    programName: "claude",
                    title: "idle",
                    focused: false,
                    contextUsage: 80
                )
            ]
        )

        controller.receive(onlyIdleAndDismissed, at: 3.0)
        #expect(controller.state.mode == .hidden)
        #expect(controller.state.criticalContextCount == 0)
    }
}
