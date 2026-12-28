import AppKit
import Foundation
import HerdrNotchCore

enum MacOSHerdrFocusExecutor {
    private static let herdrBundleIdentifier = "dev.herdr.app"

    static func make(cliURL: URL = HerdrFocusExecutor.defaultCLIURL) -> HerdrFocusExecutor {
        HerdrFocusExecutor(
            cliURL: cliURL,
            openApplication: {
                guard let appURL = await MainActor.run(body: resolveHerdrAppURL) else {
                    return
                }
                let configuration = NSWorkspace.OpenConfiguration()
                configuration.activates = true
                _ = try await NSWorkspace.shared.openApplication(at: appURL, configuration: configuration)
            },
            runCommand: HerdrFocusExecutor.runProcess
        )
    }

    @MainActor
    private static func resolveHerdrAppURL() -> URL? {
        if let runningURL =
            NSRunningApplication
            .runningApplications(withBundleIdentifier: herdrBundleIdentifier)
            .first?.bundleURL
        {
            return runningURL
        }
        if let registeredURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: herdrBundleIdentifier) {
            return registeredURL
        }
        let candidates = [
            FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Applications/Herdr.app"),
            URL(fileURLWithPath: "/Applications/Herdr.app")
        ]
        return candidates.first { FileManager.default.fileExists(atPath: $0.path) }
    }
}
