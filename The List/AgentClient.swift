//
//  AgentClient.swift
//  The List
//

import Foundation

// MARK: - DTOs
struct AgentTaskCreate: Codable {
    var clientId: String?
    var title: String
    var notes: String
    var category: String
    var priority: Int
    var expirationDate: String?
}

struct AgentTask: Codable {
    var id: String
    var clientId: String?
    var title: String
    var notes: String?
    var category: String
    var priority: Int
    var expirationDate: Date?
    var status: String
    var result: String?
    var error: String?
    var submittedAt: Date?
    var updatedAt: Date?
    var startedAt: Date?
    var finishedAt: Date?
}

struct AgentTaskList: Codable {
    var tasks: [AgentTask]
}

// MARK: - Errors
enum AgentClientError: Error, LocalizedError {
    case notConfigured
    case invalidURL
    case http(status: Int, body: String?)
    case decoding(Error)
    case transport(Error)

    var errorDescription: String? {
        switch self {
        case .notConfigured: return "Agent server URL or token is not configured."
        case .invalidURL: return "Agent server URL is invalid."
        case .http(let s, let b): return "HTTP \(s)\(b.map { ": \($0)" } ?? "")"
        case .decoding(let e): return "Decoding error: \(e.localizedDescription)"
        case .transport(let e): return "Network error: \(e.localizedDescription)"
        }
    }
}

// MARK: - JSON helpers
private enum AgentJSON {
    static let isoFormatterFractional: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    static let isoFormatter: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f
    }()

    static func decoder() -> JSONDecoder {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .custom { decoder in
            let c = try decoder.singleValueContainer()
            let s = try c.decode(String.self)
            if let date = isoFormatterFractional.date(from: s) { return date }
            if let date = isoFormatter.date(from: s) { return date }
            throw DecodingError.dataCorruptedError(in: c, debugDescription: "Invalid ISO8601 date: \(s)")
        }
        return d
    }

    static func encoder() -> JSONEncoder {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        return e
    }

    static func formatDate(_ d: Date) -> String {
        isoFormatterFractional.string(from: d)
    }
}

// MARK: - AgentClient
struct AgentClient {
    let baseURL: URL
    let bearerToken: String
    let session: URLSession

    init(baseURL: URL, bearerToken: String, session: URLSession = .shared) {
        self.baseURL = baseURL
        self.bearerToken = bearerToken
        self.session = session
    }

    @MainActor
    static func make(from settings: AgentSettings) throws -> AgentClient {
        guard settings.isConfigured, let url = settings.baseURL() else {
            throw AgentClientError.notConfigured
        }
        return AgentClient(baseURL: url, bearerToken: settings.bearerToken)
    }

    private func request(path: String, query: [URLQueryItem] = [], method: String = "GET", body: Data? = nil, authorize: Bool = true) throws -> URLRequest {
        guard var comps = URLComponents(url: baseURL.appendingPathComponent(path), resolvingAgainstBaseURL: false) else {
            throw AgentClientError.invalidURL
        }
        if !query.isEmpty { comps.queryItems = query }
        guard let url = comps.url else { throw AgentClientError.invalidURL }
        var req = URLRequest(url: url)
        req.httpMethod = method
        if authorize {
            req.setValue("Bearer \(bearerToken)", forHTTPHeaderField: "Authorization")
        }
        if let body {
            req.httpBody = body
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        return req
    }

    private func send<T: Decodable>(_ req: URLRequest, as: T.Type) async throws -> T {
        let (data, response): (Data, URLResponse)
        do {
            (data, response) = try await session.data(for: req)
        } catch {
            throw AgentClientError.transport(error)
        }
        guard let http = response as? HTTPURLResponse else {
            throw AgentClientError.http(status: -1, body: nil)
        }
        guard (200..<300).contains(http.statusCode) else {
            throw AgentClientError.http(status: http.statusCode, body: String(data: data, encoding: .utf8))
        }
        do {
            return try AgentJSON.decoder().decode(T.self, from: data)
        } catch {
            throw AgentClientError.decoding(error)
        }
    }

    // MARK: Public API

    @MainActor
    func submit(_ item: ListItem) async throws -> AgentTask {
        let payload = AgentTaskCreate(
            clientId: nil,
            title: item.title,
            notes: item.notes,
            category: item.category.rawValue,
            priority: item.priority.rawValue,
            expirationDate: item.expirationDate.map { AgentJSON.formatDate($0) }
        )
        let body = try AgentJSON.encoder().encode(payload)
        let req = try request(path: "tasks", method: "POST", body: body)
        return try await send(req, as: AgentTask.self)
    }

    func fetchUpdates(since: Date?) async throws -> [AgentTask] {
        var query: [URLQueryItem] = []
        if let since {
            query.append(URLQueryItem(name: "since", value: AgentJSON.formatDate(since)))
        }
        let req = try request(path: "tasks", query: query)
        let list = try await send(req, as: AgentTaskList.self)
        return list.tasks
    }

    func fetch(id: String) async throws -> AgentTask {
        let req = try request(path: "tasks/\(id)")
        return try await send(req, as: AgentTask.self)
    }

    // Connectivity helpers

    func ping() async throws {
        let req = try request(path: "healthz", authorize: false)
        let (_, resp) = try await session.data(for: req)
        guard let http = resp as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw AgentClientError.http(status: (resp as? HTTPURLResponse)?.statusCode ?? -1, body: nil)
        }
    }

    func pingAuthorized() async throws {
        _ = try await fetchUpdates(since: Date().addingTimeInterval(-60))
    }
}

// MARK: - Mapping helpers
extension AgentStatus {
    init(server: String) {
        self = AgentStatus(rawValue: server) ?? .none
    }
}
