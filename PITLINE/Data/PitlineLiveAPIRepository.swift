import Foundation

protocol PitlineLiveStateProviding {
    func currentLiveState() async throws -> PitlineLiveAPIState
}

struct PitlineLiveAPIClient: PitlineLiveStateProviding {
    var baseURL: URL
    var urlSession: URLSession = .shared
    var decoder: JSONDecoder = JSONDecoder()

    nonisolated init(baseURL: URL,
                     urlSession: URLSession = .shared,
                     decoder: JSONDecoder = JSONDecoder()) {
        self.baseURL = baseURL
        self.urlSession = urlSession
        self.decoder = decoder
    }

    func currentLiveState() async throws -> PitlineLiveAPIState {
        try await decode(PitlineLiveAPIState.self, path: "/live/current")
    }

    func latestEventEnvelope() async throws -> PitlineLiveEventEnvelope {
        try await decode(PitlineLiveEventEnvelope.self, path: "/live/events")
    }

    func liveStateStream() -> AsyncThrowingStream<PitlineLiveAPIState, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    let endpoint = try endpointURL(path: "/live/stream")
                    let (bytes, response) = try await urlSession.bytes(from: endpoint)
                    guard let httpResponse = response as? HTTPURLResponse else {
                        throw PitlineLiveAPIError.nonHTTPResponse
                    }
                    guard 200..<300 ~= httpResponse.statusCode else {
                        throw PitlineLiveAPIError.statusCode(httpResponse.statusCode)
                    }

                    // Emit on each `data:` line. URLSession.AsyncLineSequence does not
                    // reliably surface the trailing blank-line terminator that the SSE
                    // spec uses to demarcate events, so the previous "wait for empty
                    // line" parser hung after the first event was buffered. Each PITLINE
                    // SSE event carries a single full-state JSON in one `data:` line, so
                    // we can decode and yield immediately.
                    for try await line in bytes.lines {
                        if Task.isCancelled { break }
                        if line.hasPrefix("data:") {
                            let payload = String(line.dropFirst("data:".count)).trimmingCharacters(in: .whitespaces)
                            try emitServerSentEvent([payload], to: continuation)
                        }
                    }
                    continuation.finish()
                } catch is CancellationError {
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }

            continuation.onTermination = { _ in
                task.cancel()
            }
        }
    }

    private func decode<T: Decodable>(_ type: T.Type, path: String) async throws -> T {
        let endpoint = try endpointURL(path: path)
        let (data, response) = try await urlSession.data(from: endpoint)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw PitlineLiveAPIError.nonHTTPResponse
        }
        guard 200..<300 ~= httpResponse.statusCode else {
            throw PitlineLiveAPIError.statusCode(httpResponse.statusCode)
        }
        return try decoder.decode(type, from: data)
    }

    private func endpointURL(path: String) throws -> URL {
        guard var components = URLComponents(url: baseURL, resolvingAgainstBaseURL: false) else {
            throw PitlineLiveAPIError.invalidBaseURL
        }
        let cleanBase = components.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        let cleanPath = path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        if cleanBase.isEmpty {
            components.path = "/\(cleanPath)"
        } else {
            components.path = "/\(cleanBase)/\(cleanPath)"
        }
        guard let url = components.url else {
            throw PitlineLiveAPIError.invalidEndpoint(path)
        }
        return url
    }

    private func emitServerSentEvent(_ dataLines: [String],
                                     to continuation: AsyncThrowingStream<PitlineLiveAPIState, Error>.Continuation) throws {
        guard !dataLines.isEmpty else { return }
        let payload = dataLines.joined(separator: "\n")
        guard let data = payload.data(using: .utf8) else { return }
        continuation.yield(try decoder.decode(PitlineLiveAPIState.self, from: data))
    }
}

struct PitlineLiveFileRepository: PitlineLiveStateProviding {
    var fileURL: URL
    var decoder: JSONDecoder = JSONDecoder()

    func currentLiveState() async throws -> PitlineLiveAPIState {
        let data = try Data(contentsOf: fileURL)
        return try decoder.decode(PitlineLiveAPIState.self, from: data)
    }
}

struct PitlineLiveEventEnvelope: Codable, Hashable, Sendable {
    var schemaVersion: String
    var responseGeneratedAt: PitlineInstant
    var latestEvent: PitlineLiveAPIState.Event?
    var recentEvents: [PitlineLiveAPIState.Event]?
}

enum PitlineLiveAPIError: Error, Hashable, Sendable {
    case invalidBaseURL
    case invalidEndpoint(String)
    case nonHTTPResponse
    case statusCode(Int)
}

enum PitlineLiveAPIConfiguration {
    nonisolated static let environmentKey = "PITLINE_LIVE_API_BASE_URL"

    nonisolated static func developmentBaseURL(environment: [String: String] = ProcessInfo.processInfo.environment) -> URL? {
        #if DEBUG
        guard let rawValue = environment[environmentKey],
              let url = URL(string: rawValue),
              let scheme = url.scheme?.lowercased(),
              ["http", "https"].contains(scheme) else {
            return nil
        }
        return url
        #else
        return nil
        #endif
    }

    nonisolated static func developmentClient(environment: [String: String] = ProcessInfo.processInfo.environment) -> PitlineLiveAPIClient? {
        guard let baseURL = developmentBaseURL(environment: environment) else { return nil }
        return PitlineLiveAPIClient(baseURL: baseURL)
    }
}
