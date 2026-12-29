import CoreGraphics
import Foundation
import HerdrNotchCore
import Testing

private final class LockedController: @unchecked Sendable {
    private let lock = NSLock()
    private var controller = NotchController()

    func receive(_ snapshot: HerdrSnapshot, at now: TimeInterval) {
        lock.lock()
        defer { lock.unlock() }
        controller.receive(snapshot, at: now)
    }

    func tick(at now: TimeInterval) {
        lock.lock()
        defer { lock.unlock() }
        controller.tick(at: now)
    }

    var state: NotchState {
        lock.lock()
        defer { lock.unlock() }
        return controller.state
    }

    func presentation(screen: NotchScreen, pointer: CGPoint) -> NotchPresentation? {
        lock.lock()
        defer { lock.unlock() }
        return controller.update(screens: [screen], pointer: pointer, mode: controller.state.mode)
    }
}

struct NotchBridgeServerTests {
    @Test func getHealthOverLoopbackReturnsOK() async throws {
        let server = NotchBridgeServer(port: 0) { _ in }
        let port = try await server.start()
        defer { server.stop() }

        let url = URL(string: "http://127.0.0.1:\(port)/health")!
        let (data, response) = try await URLSession.shared.data(from: url)
        let http = try #require(response as? HTTPURLResponse)

        #expect(http.statusCode == 200)
        #expect(String(decoding: data, as: UTF8.self) == "ok")
    }

    @Test func postStateUpdatesNotchStateAndPresentationAcrossLifecycle() async throws {
        let box = LockedController()
        let server = NotchBridgeServer(port: 0) { snapshot in
            box.receive(snapshot, at: snapshot.sentAt / 1000)
        }
        let port = try await server.start()
        defer { server.stop() }

        let screen = NotchScreen(
            id: 1,
            frame: CGRect(x: 0, y: 0, width: 1512, height: 982),
            menuBarHeight: 37,
            topSafeAreaInset: 37,
            auxiliaryTopLeftArea: CGRect(x: 0, y: 945, width: 656, height: 37),
            auxiliaryTopRightArea: CGRect(x: 856, y: 945, width: 656, height: 37)
        )
        let pointer = CGPoint(x: 100, y: 100)
        let url = URL(string: "http://127.0.0.1:\(port)/state")!

        let blockedBody = """
            {
              "sentAt": 1000,
              "window": { "active": false, "visible": true },
              "focused": { "agent": null, "terminal": null, "space": null },
              "agents": [
                {
                  "address": "local/herdr-notch/1",
                  "status": "blocked",
                  "since": 1000,
                  "seq": 1,
                  "spaceName": "herdr-notch",
                  "tabName": "bridge",
                  "programName": "claude",
                  "title": "waiting",
                  "focused": false
                }
              ]
            }
            """
        let blockedResponse = try await post(url: url, body: Data(blockedBody.utf8))
        #expect(blockedResponse.statusCode == 200)
        #expect(box.state.connection == .connected)
        #expect(box.state.mode == .compact)
        #expect(box.state.avatar == .blocked)
        #expect(box.state.showsBlockedCue == true)
        let compactPresentation = try #require(box.presentation(screen: screen, pointer: pointer))
        #expect(compactPresentation.frame.width == 344)
        #expect(compactPresentation.hitRect == compactPresentation.frame)

        let doneBody = """
            {
              "sentAt": 2000,
              "window": { "active": false, "visible": true },
              "focused": { "agent": null, "terminal": null, "space": null },
              "agents": [
                {
                  "address": "local/herdr-notch/1",
                  "status": "done",
                  "since": 2000,
                  "seq": 2,
                  "spaceName": "herdr-notch",
                  "tabName": "bridge",
                  "programName": "claude",
                  "title": "finished",
                  "focused": false
                }
              ]
            }
            """
        let doneResponse = try await post(url: url, body: Data(doneBody.utf8))
        #expect(doneResponse.statusCode == 200)
        #expect(box.state.mode == .compact)
        #expect(box.state.avatar == .done)
        #expect(box.state.showsBlockedCue == false)
        let donePresentation = try #require(box.presentation(screen: screen, pointer: pointer))
        #expect(donePresentation.frame.width == 344)

        let viewedBody = """
            {
              "sentAt": 3000,
              "window": { "active": true, "visible": true },
              "focused": { "agent": "local/herdr-notch/1", "terminal": "local/herdr-notch/1", "space": "herdr-notch" },
              "agents": [
                {
                  "address": "local/herdr-notch/1",
                  "status": "done",
                  "since": 2000,
                  "seq": 2,
                  "spaceName": "herdr-notch",
                  "tabName": "bridge",
                  "programName": "claude",
                  "title": "finished",
                  "focused": true
                }
              ]
            }
            """
        let viewedResponse = try await post(url: url, body: Data(viewedBody.utf8))
        #expect(viewedResponse.statusCode == 200)
        #expect(box.state.mode == .hidden)
        #expect(box.state.avatar == nil)
        let hiddenPresentation = try #require(box.presentation(screen: screen, pointer: pointer))
        #expect(hiddenPresentation.hitRect == hiddenPresentation.frame)
    }

    @Test func invalidRequestsReturn4xxWithoutCorruptingCurrentAgentState() async throws {
        let box = LockedController()
        let server = NotchBridgeServer(port: 0, maxBodyBytes: 1024) { snapshot in
            box.receive(snapshot, at: snapshot.sentAt / 1000)
        }
        let port = try await server.start()
        defer { server.stop() }

        let stateURL = URL(string: "http://127.0.0.1:\(port)/state")!
        let validBody = """
            {
              "sentAt": 1000,
              "window": { "active": false, "visible": true },
              "focused": { "agent": null, "terminal": null, "space": null },
              "agents": [
                {
                  "address": "local/herdr-notch/1",
                  "status": "working",
                  "since": 1000,
                  "seq": 1,
                  "spaceName": "herdr-notch",
                  "tabName": "bridge",
                  "programName": "claude",
                  "title": "building",
                  "focused": false
                }
              ]
            }
            """
        let initialResponse = try await post(url: stateURL, body: Data(validBody.utf8))
        #expect(initialResponse.statusCode == 200)
        let expectedState = box.state
        #expect(expectedState.agents.map(\.address) == ["local/herdr-notch/1"])

        let malformedResponse = try await post(url: stateURL, body: Data("{not-json".utf8))
        #expect(malformedResponse.statusCode == 400)

        let oversizedBody = Data(repeating: UInt8(ascii: "a"), count: 2048)
        let oversizedResponse = try await post(url: stateURL, body: oversizedBody)
        #expect(oversizedResponse.statusCode == 413)

        let unknownURL = URL(string: "http://127.0.0.1:\(port)/unknown")!
        let (_, unknownRaw) = try await URLSession.shared.data(from: unknownURL)
        let unknownResponse = try #require(unknownRaw as? HTTPURLResponse)
        #expect(unknownResponse.statusCode == 404)

        let (_, wrongMethodRaw) = try await URLSession.shared.data(from: stateURL)
        let wrongMethodResponse = try #require(wrongMethodRaw as? HTTPURLResponse)
        #expect(wrongMethodResponse.statusCode == 405)

        let healthURL = URL(string: "http://127.0.0.1:\(port)/health")!
        let (_, healthRaw) = try await URLSession.shared.data(from: healthURL)
        let healthResponse = try #require(healthRaw as? HTTPURLResponse)
        #expect(healthResponse.statusCode == 200)

        #expect(box.state == expectedState)
    }

    @Test func bridgeConnectivityTracksLiveSnapshotsAndTimeout() async throws {
        let box = LockedController()
        #expect(box.state.connection == .disconnected)

        let server = NotchBridgeServer(port: 0) { snapshot in
            box.receive(snapshot, at: snapshot.sentAt / 1000)
        }
        let port = try await server.start()
        defer { server.stop() }

        let url = URL(string: "http://127.0.0.1:\(port)/state")!
        let heartbeat = """
            {
              "sentAt": 10000,
              "window": { "active": false, "visible": true },
              "focused": { "agent": null, "terminal": null, "space": null },
              "agents": []
            }
            """
        let response = try await post(url: url, body: Data(heartbeat.utf8))
        #expect(response.statusCode == 200)
        #expect(box.state.connection == .connected)

        box.tick(at: 40)
        #expect(box.state.connection == .disconnected)
    }

    @Test func decodesContextUsageWhenPresentNullOrOmittedAndClassifiesLevels() async throws {
        let box = LockedController()
        let server = NotchBridgeServer(port: 0) { snapshot in
            box.receive(snapshot, at: snapshot.sentAt / 1000)
        }
        let port = try await server.start()
        defer { server.stop() }

        let url = URL(string: "http://127.0.0.1:\(port)/state")!
        let payload = """
            {
              "sentAt": 1000,
              "window": { "active": false, "visible": true },
              "focused": { "agent": null, "terminal": null, "space": null },
              "agents": [
                {
                  "address": "local/t1",
                  "status": "working",
                  "since": 1000,
                  "seq": 3,
                  "spaceName": "notch",
                  "tabName": "one",
                  "programName": "claude",
                  "title": "one",
                  "focused": false,
                  "contextUsage": 16
                },
                {
                  "address": "local/t2",
                  "status": "working",
                  "since": 1000,
                  "seq": 2,
                  "spaceName": "notch",
                  "tabName": "two",
                  "programName": "codex",
                  "title": "two",
                  "focused": false,
                  "contextUsage": null
                },
                {
                  "address": "local/t3",
                  "status": "working",
                  "since": 1000,
                  "seq": 1,
                  "spaceName": "notch",
                  "tabName": "three",
                  "programName": "agy",
                  "title": "three",
                  "focused": false
                }
              ]
            }
            """
        let response = try await post(url: url, body: Data(payload.utf8))
        #expect(response.statusCode == 200)
        #expect(box.state.agents.map(\.contextUsage) == [16, nil, nil])
        #expect(ContextUsageLevel(percentage: 0) == .normal)
        #expect(ContextUsageLevel(percentage: 14) == .normal)
        #expect(ContextUsageLevel(percentage: 15) == .warning)
        #expect(ContextUsageLevel(percentage: 19) == .warning)
        #expect(ContextUsageLevel(percentage: 20) == .critical)
        #expect(ContextUsageLevel(percentage: 100) == .critical)
    }

    private func post(url: URL, body: Data) async throws -> HTTPURLResponse {
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = body
        let (_, response) = try await URLSession.shared.data(for: request)
        return try #require(response as? HTTPURLResponse)
    }
}
