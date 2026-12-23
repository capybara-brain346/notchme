import Foundation
import NotchmeCore

/// Watches the OpenCode services of this user. Their events go to HookIntake, like those of notch-hook.
@MainActor
final class OpenCodeClient {
    private let intake: HookIntake
    private let folder = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(Config.openCodeStateDir)
    private var services: [OpenCodeService: Task<Void, Never>] = [:]

    init(intake: HookIntake) { self.intake = intake }

    func start() {
        Task {
            while true {
                scan()
                try? await Task.sleep(for: .seconds(Config.openCodePollInterval))
            }
        }
    }

    private func scan() {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []

        for name in names where OpenCodeService.isRegistration(name) {
            let file = folder.appendingPathComponent(name)

            // By service, not by file: one service can stand in two files, and must not give two cards.
            guard let service = OpenCodeService.read(file), services[service] == nil else { continue }

            let connection = OpenCodeConnection(service: service, file: file, intake: intake)
            services[service] = Task {
                await connection.run()
                services[service] = nil
            }
        }
    }
}

/// One service: its event stream in, the user's decisions out.
@MainActor
private final class OpenCodeConnection {
    private let service: OpenCodeService
    private let file: URL
    private let intake: HookIntake
    private let api: OpenCodeAPI
    private var translator = OpenCodeTranslator()
    private var channels: [String: ReplyChannel] = [:]      // by permission or form id

    init(service: OpenCodeService, file: URL, intake: HookIntake) {
        self.service = service
        self.file = file
        self.intake = intake
        api = OpenCodeAPI(service: service)
    }

    /// Returns when the service is gone: its file is removed or changed, or its process ended.
    func run() async {
        repeat {
            try? await listen()
            try? await Task.sleep(for: .seconds(Config.openCodePollInterval))
        } while OpenCodeService.read(file) == service

        deliver(translator.end())
    }

    private func listen() async throws {
        // The registration can be old, with another program on its port now.
        guard try await api.get("/api/info")?["pid"]?.int == Int(service.pid) else { return }

        try await api.events { [self] in try await take($0) }
    }

    /// The stream waits while this runs, so the order of the events holds.
    private func take(_ envelope: JSON) async throws {
        // The first event: from here on nothing is missed, so read what already waits.
        if envelope.first("type") == "server.connected" { return try await resync() }

        if let session = OpenCodeTranslator.session(of: envelope) { try await lookUp(session) }
        deliver(translator.translate(envelope))
    }

    private func resync() async throws {
        guard let active = try await api.get("/api/session/active")?["data"]?.object else { throw URLError(.badServerResponse) }

        var permissions: [JSON] = []
        var forms: [JSON] = []

        for session in translator.openSessions.union(active.keys) {
            // Read again: the title can be new. A deleted session keeps what we know of it.
            if let info = try await api.get("/api/session/\(session)")?["data"] { translator.register(session, info) }
            try await lookUp(session)
            permissions += try await api.get("/api/session/\(session)/permission")?["data"]?.array ?? []
            forms += try await api.get("/api/session/\(session)/form")?["data"]?.array ?? []
        }

        deliver(translator.resync(active: Array(active.keys), permissions: permissions, forms: forms))
    }

    /// Reads the session and its ancestors, when not known yet.
    private func lookUp(_ session: String) async throws {
        while let id = translator.missing(session) {
            translator.register(id, try await api.get("/api/session/\(id)")?["data"])
        }
    }

    private func deliver(_ outputs: [OpenCodeTranslator.Output]) {
        for output in outputs {
            switch output {
            case .event(let payload): hand(payload, nil)
            case .request(let payload, let request): hand(payload, request)
            case .close(let id): channels.removeValue(forKey: id)?.close()
            }
        }
    }

    private func hand(_ payload: JSON, _ request: OpenCodeRequest?) {
        let session = payload.first("session_id") ?? ""
        let channel = ReplyChannel { [weak self] reply in
            Task { @MainActor in await self?.answer(reply, session: session, request: request) }
        }

        if let request { channels[request.id] = channel }
        intake.handle(HookMessage(source: "opencode", payload: payload), channel)
    }

    private func answer(_ reply: JSON?, session: String, request: OpenCodeRequest?) async {
        if reply?["abort"]?.bool == true {
            _ = await api.send(.interrupt(session: session))
            return
        }

        guard let request, let call = request.call(for: reply) else { return }

        let status = await api.send(call) ?? 0

        // 404 and 409: settled elsewhere. After another failure the request still waits.
        if !(200..<300).contains(status), status != 404, status != 409 { deliver(translator.reopen(request.id)) }
    }
}

/// HTTP to one service on this machine. The password is never logged, and never leaves the machine.
private struct OpenCodeAPI: Sendable {
    let service: OpenCodeService

    /// No cache, no cookies, no proxy, no redirect.
    private static let http: URLSession = {
        let c = URLSessionConfiguration.ephemeral
        c.urlCache = nil
        c.httpCookieStorage = nil
        c.httpShouldSetCookies = false
        c.urlCredentialStorage = nil
        c.connectionProxyDictionary = [:]

        return URLSession(configuration: c, delegate: NoRedirects(), delegateQueue: nil)
    }()

    /// nil when the service does not have it.
    func get(_ path: String) async throws -> JSON? {
        let (data, response) = try await Self.http.data(for: request("GET", path))

        switch (response as? HTTPURLResponse)?.statusCode {
        case 200: return JSON.parse(data)
        case 404: return nil
        default: throw URLError(.badServerResponse)
        }
    }

    /// The status code; nil when the call did not arrive.
    func send(_ call: OpenCodeCall) async -> Int? {
        var r = request(call.method, call.path)

        if let body = call.body {
            r.httpBody = body.data()
            r.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }

        let response = try? await Self.http.data(for: r).1

        return (response as? HTTPURLResponse)?.statusCode
    }

    /// Reads the event stream off the main thread until the connection is lost, or not even a heartbeat arrives.
    func events(_ take: @MainActor (JSON) async throws -> Void) async throws {
        var r = request("GET", "/api/event")
        r.timeoutInterval = Config.openCodeSilenceTimeout
        r.setValue("text/event-stream", forHTTPHeaderField: "Accept")
        r.setValue("identity", forHTTPHeaderField: "Accept-Encoding")

        let (bytes, response) = try await Self.http.bytes(for: r)
        defer { bytes.task.cancel() }
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }

        var parser = SSEParser()

        for try await byte in bytes {
            if let event = parser.push(byte) { try await take(event) }
        }
    }

    private func request(_ method: String, _ path: String) -> URLRequest {
        var r = URLRequest(url: service.url.appending(path: path), timeoutInterval: Config.openCodeRequestTimeout)
        r.httpMethod = method

        let credentials = Data("opencode:\(service.password)".utf8).base64EncodedString()
        r.setValue("Basic \(credentials)", forHTTPHeaderField: "Authorization")

        return r
    }
}

private final class NoRedirects: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}
