import Foundation
import Network

private final class StartGate: @unchecked Sendable {
    private let lock = NSLock()
    private var continuation: CheckedContinuation<UInt16, Error>?

    init(_ continuation: CheckedContinuation<UInt16, Error>) {
        self.continuation = continuation
    }

    func resume(with result: Result<UInt16, Error>) {
        lock.lock()
        let pending = continuation
        continuation = nil
        lock.unlock()
        pending?.resume(with: result)
    }
}

public enum NotchBridgeServerError: Error, Sendable {
    case invalidPort
    case failedToBind(String)
}

public final class NotchBridgeServer: @unchecked Sendable {
    public static let defaultPort: UInt16 = 47821
    public static let defaultMaxBodyBytes = 262_144
    private static let maxHeaderBytes = 16_384

    private let port: UInt16
    private let maxBodyBytes: Int
    private let onSnapshot: @Sendable (HerdrSnapshot) -> Void
    private let queue = DispatchQueue(label: "herdr-notch.bridge-server")
    private var listener: NWListener?

    public init(
        port: UInt16 = NotchBridgeServer.defaultPort,
        maxBodyBytes: Int = NotchBridgeServer.defaultMaxBodyBytes,
        onSnapshot: @escaping @Sendable (HerdrSnapshot) -> Void
    ) {
        self.port = port
        self.maxBodyBytes = maxBodyBytes
        self.onSnapshot = onSnapshot
    }

    public func start() async throws -> UInt16 {
        let parameters = NWParameters.tcp
        parameters.allowLocalEndpointReuse = true
        let endpointPort: NWEndpoint.Port
        if port == 0 {
            endpointPort = .any
        } else if let nwPort = NWEndpoint.Port(rawValue: port) {
            endpointPort = nwPort
        } else {
            throw NotchBridgeServerError.invalidPort
        }
        parameters.requiredLocalEndpoint = .hostPort(host: .ipv4(.loopback), port: endpointPort)

        let listener = try NWListener(using: parameters)
        self.listener = listener

        listener.newConnectionHandler = { [weak self] connection in
            self?.handle(connection)
        }

        return try await withCheckedThrowingContinuation { continuation in
            let gate = StartGate(continuation)
            listener.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    if let boundPort = listener.port?.rawValue {
                        gate.resume(with: .success(boundPort))
                    } else {
                        gate.resume(with: .failure(NotchBridgeServerError.failedToBind("Missing bound port")))
                    }
                case .failed(let error):
                    gate.resume(with: .failure(NotchBridgeServerError.failedToBind(String(describing: error))))
                case .cancelled:
                    gate.resume(with: .failure(NotchBridgeServerError.failedToBind("Listener cancelled")))
                default:
                    break
                }
            }
            listener.start(queue: queue)
        }
    }

    public func stop() {
        queue.sync {
            listener?.cancel()
            listener = nil
        }
    }

    private func handle(_ connection: NWConnection) {
        connection.start(queue: queue)
        receiveRequest(on: connection, buffer: Data())
    }

    private func receiveRequest(on connection: NWConnection, buffer: Data) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 65536) { [weak self] data, _, isComplete, error in
            guard let self else {
                connection.cancel()
                return
            }
            if error != nil {
                connection.cancel()
                return
            }
            var accumulated = buffer
            if let data {
                accumulated.append(data)
            }
            let separator = Data("\r\n\r\n".utf8)
            guard let headerRange = accumulated.range(of: separator) else {
                if accumulated.count > Self.maxHeaderBytes {
                    self.sendResponse(
                        status: 413, reason: "Content Too Large", body: "payload too large", on: connection)
                } else if isComplete {
                    self.sendResponse(status: 400, reason: "Bad Request", body: "bad request", on: connection)
                } else {
                    self.receiveRequest(on: connection, buffer: accumulated)
                }
                return
            }
            if headerRange.lowerBound > Self.maxHeaderBytes {
                self.sendResponse(status: 413, reason: "Content Too Large", body: "payload too large", on: connection)
                return
            }
            let headerText = String(decoding: accumulated[..<headerRange.lowerBound], as: UTF8.self)
            let lines = headerText.components(separatedBy: "\r\n")
            guard let requestLine = lines.first else {
                self.sendResponse(status: 400, reason: "Bad Request", body: "bad request", on: connection)
                return
            }
            let parts = requestLine.split(separator: " ", maxSplits: 2)
            guard parts.count >= 2 else {
                self.sendResponse(status: 400, reason: "Bad Request", body: "bad request", on: connection)
                return
            }
            let method = String(parts[0])
            let path = String(parts[1])
            let contentLength: Int
            switch self.parseContentLength(from: lines.dropFirst()) {
            case .missing:
                contentLength = 0
            case .valid(let length):
                contentLength = length
            case .invalid:
                self.sendResponse(status: 400, reason: "Bad Request", body: "invalid content-length", on: connection)
                return
            }
            if contentLength > self.maxBodyBytes {
                self.sendResponse(status: 413, reason: "Content Too Large", body: "payload too large", on: connection)
                return
            }
            let bodyStart = headerRange.upperBound
            let body = accumulated[bodyStart...]
            if body.count > self.maxBodyBytes {
                self.sendResponse(status: 413, reason: "Content Too Large", body: "payload too large", on: connection)
                return
            }
            if body.count < contentLength {
                if isComplete {
                    self.sendResponse(status: 400, reason: "Bad Request", body: "incomplete body", on: connection)
                } else {
                    self.receiveRequest(on: connection, buffer: accumulated)
                }
                return
            }
            let bodySlice = Data(body.prefix(contentLength))
            self.route(method: method, path: path, body: bodySlice, on: connection)
        }
    }

    private enum ContentLengthResult {
        case missing
        case valid(Int)
        case invalid
    }

    private func parseContentLength(from headerLines: ArraySlice<String>) -> ContentLengthResult {
        for line in headerLines {
            guard let colon = line.firstIndex(of: ":") else { continue }
            let name = line[..<colon].trimmingCharacters(in: .whitespaces).lowercased()
            if name == "content-length" {
                let value = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
                guard let parsed = Int(value), parsed >= 0 else {
                    return .invalid
                }
                return .valid(parsed)
            }
        }
        return .missing
    }

    private func route(method: String, path: String, body: Data, on connection: NWConnection) {
        switch path {
        case "/health":
            guard method == "GET" else {
                sendResponse(status: 405, reason: "Method Not Allowed", body: "method not allowed", on: connection)
                return
            }
            sendResponse(status: 200, reason: "OK", body: "ok", on: connection)
        case "/state":
            guard method == "POST" else {
                sendResponse(status: 405, reason: "Method Not Allowed", body: "method not allowed", on: connection)
                return
            }
            guard let snapshot = try? JSONDecoder().decode(HerdrSnapshot.self, from: body) else {
                sendResponse(status: 400, reason: "Bad Request", body: "invalid json", on: connection)
                return
            }
            onSnapshot(snapshot)
            sendResponse(status: 200, reason: "OK", body: "ok", on: connection)
        default:
            sendResponse(status: 404, reason: "Not Found", body: "not found", on: connection)
        }
    }

    private func sendResponse(status: Int, reason: String, body: String, on connection: NWConnection) {
        let bodyData = Data(body.utf8)
        let header =
            "HTTP/1.1 \(status) \(reason)\r\n"
            + "Content-Type: text/plain; charset=utf-8\r\n"
            + "Content-Length: \(bodyData.count)\r\n"
            + "Connection: close\r\n"
            + "\r\n"
        var response = Data(header.utf8)
        response.append(bodyData)
        connection.send(
            content: response,
            completion: .contentProcessed { _ in
                connection.cancel()
            }
        )
    }
}
