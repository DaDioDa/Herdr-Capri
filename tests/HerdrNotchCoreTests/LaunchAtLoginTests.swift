import Foundation
import HerdrNotchCore
import Testing

private final class StubLaunchAtLoginService: LaunchAtLoginService, @unchecked Sendable {
    var status: LaunchAtLoginStatus
    var registerCount = 0
    var unregisterCount = 0
    var registerError: (any Error)?
    var unregisterError: (any Error)?
    var statusAfterRegister: LaunchAtLoginStatus?
    var statusAfterUnregister: LaunchAtLoginStatus?

    init(status: LaunchAtLoginStatus) {
        self.status = status
    }

    func register() throws {
        registerCount += 1
        if let registerError {
            throw registerError
        }
        status = statusAfterRegister ?? .enabled
    }

    func unregister() throws {
        unregisterCount += 1
        if let unregisterError {
            throw unregisterError
        }
        status = statusAfterUnregister ?? .notRegistered
    }
}

struct LaunchAtLoginTests {
    @Test func togglingOnRegistersAndReflectsEnabledState() {
        let service = StubLaunchAtLoginService(status: .notRegistered)
        let controller = LaunchAtLoginController(service: service)

        #expect(controller.status == .notRegistered)
        #expect(controller.isEnabled == false)

        let result = controller.toggle()

        #expect(service.registerCount == 1)
        #expect(service.unregisterCount == 0)
        #expect(result == .enabled)
        #expect(controller.isEnabled == true)
    }

    @Test func togglingOffUnregistersWhenCurrentlyEnabled() {
        let service = StubLaunchAtLoginService(status: .enabled)
        let controller = LaunchAtLoginController(service: service)

        let result = controller.toggle()

        #expect(service.registerCount == 0)
        #expect(service.unregisterCount == 1)
        #expect(result == .notRegistered)
        #expect(controller.isEnabled == false)
    }

    @Test func requiresApprovalReflectsStatusAndRetriesRegistration() {
        let service = StubLaunchAtLoginService(status: .requiresApproval)
        service.statusAfterRegister = .requiresApproval
        let controller = LaunchAtLoginController(service: service)

        #expect(controller.status == .requiresApproval)
        #expect(controller.isEnabled == false)

        let result = controller.toggle()

        #expect(service.registerCount == 1)
        #expect(result == .requiresApproval)
    }

    @Test func registrationFailurePreservesCurrentStateWithoutCrashing() {
        enum StubError: Error { case operationNotPermitted }
        let service = StubLaunchAtLoginService(status: .notRegistered)
        service.registerError = StubError.operationNotPermitted
        let controller = LaunchAtLoginController(service: service)

        let result = controller.toggle()

        #expect(service.registerCount == 1)
        #expect(result == .notRegistered)
        #expect(controller.isEnabled == false)
    }
}
