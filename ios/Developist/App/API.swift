import Foundation
import Security

/// Shared "Connie Apps" Supabase project. The publishable key is safe to ship:
/// Row Level Security on every developist_ table decides what each person can see.
enum SupabaseConfig {
    static let url = URL(string: "https://bkrhwgffmqufqlpgsssj.supabase.co")!
    static let publishableKey = "sb_publishable_-LWGYK6tH8J8PkJgu-_YEw_-Fl0L4aG"
    static let bucket = "developist"
    static let site = URL(string: "https://thedevelopist.com")!
}

struct AuthSession: Codable {
    var accessToken: String
    var refreshToken: String
    var expiresAt: Date
    var userID: UUID
    var email: String?
}

struct APIError: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}

/// Small client for Supabase Auth, the REST API, Storage and Edge Functions. No packages needed.
final class API: @unchecked Sendable {
    static let shared = API()

    private(set) var session: AuthSession?
    private let sessionKey = "developist.session"

    let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        d.dateDecodingStrategy = .custom { decoder in
            let text = try decoder.singleValueContainer().decode(String.self)
            if let date = API.parseDate(text) { return date }
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Bad date \(text)"))
        }
        return d
    }()

    /// Postgres sends microseconds ("2026-12-05T20:01:02.123456+00:00"); trim to milliseconds first.
    static func parseDate(_ raw: String) -> Date? {
        var text = raw.replacingOccurrences(of: " ", with: "T")
        if let dot = text.firstIndex(of: ".") {
            let after = text[text.index(after: dot)...]
            let digits = after.prefix { $0.isNumber }
            let rest = after.dropFirst(digits.count)
            text = String(text[..<dot]) + "." + String(digits.prefix(3)).padding(toLength: 3, withPad: "0", startingAt: 0) + rest
        }
        let withFraction = ISO8601DateFormatter()
        withFraction.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = withFraction.date(from: text) { return d }
        if let d = ISO8601DateFormatter().date(from: text) { return d }
        let day = DateFormatter(); day.dateFormat = "yyyy-MM-dd"; day.locale = Locale(identifier: "en_US_POSIX")
        return day.date(from: String(raw.prefix(10)))
    }

    static func iso(_ d: Date) -> String {
        let f = ISO8601DateFormatter(); f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f.string(from: d)
    }

    init() {
        if let data = Keychain.load(sessionKey) { session = try? JSONDecoder().decode(AuthSession.self, from: data) }
        #if DEBUG
        if Demo.role != nil { useSampleSession() }
        #endif
    }

    #if DEBUG
    /// Sample mode signs in as the sample client or the studio, without touching the saved real sign-in.
    func useSampleSession() {
        if Demo.role != nil {
            session = AuthSession(accessToken: "demo", refreshToken: "demo", expiresAt: .distantFuture, userID: UUID(), email: Demo.email)
        } else {
            session = Keychain.load(sessionKey).flatMap { try? JSONDecoder().decode(AuthSession.self, from: $0) }
        }
    }
    #endif

    var isSignedIn: Bool { session != nil }
    var email: String? { session?.email?.lowercased() }

    // MARK: Auth (email code, same as the other Connie Apps)

    func sendCode(to email: String) async throws {
        let body = try JSONSerialization.data(withJSONObject: ["email": email, "create_user": true])
        try await send(SupabaseConfig.url.appendingPathComponent("auth/v1/otp"), method: "POST", body: body, auth: false)
    }

    func verifyCode(email: String, code: String) async throws {
        let body = try JSONSerialization.data(withJSONObject: ["type": "email", "email": email, "token": code])
        let data = try await send(SupabaseConfig.url.appendingPathComponent("auth/v1/verify"), method: "POST", body: body, auth: false)
        try storeSession(from: data)
    }

    /// Email and password sign-in, for the App Store review account.
    func signIn(email: String, password: String) async throws {
        var parts = URLComponents(url: SupabaseConfig.url.appendingPathComponent("auth/v1/token"), resolvingAgainstBaseURL: false)!
        parts.queryItems = [URLQueryItem(name: "grant_type", value: "password")]
        let body = try JSONSerialization.data(withJSONObject: ["email": email, "password": password])
        let data = try await send(parts.url!, method: "POST", body: body, auth: false)
        try storeSession(from: data)
    }

    func signOut() {
        session = nil
        Keychain.delete(sessionKey)
    }

    private func storeSession(from data: Data) throws {
        struct Reply: Decodable {
            struct User: Decodable { let id: UUID; let email: String? }
            let accessToken: String
            let refreshToken: String
            let expiresIn: Double?
            let user: User
        }
        let reply = try decoder.decode(Reply.self, from: data)
        save(AuthSession(accessToken: reply.accessToken, refreshToken: reply.refreshToken,
                         expiresAt: Date().addingTimeInterval(reply.expiresIn ?? 3600),
                         userID: reply.user.id, email: reply.user.email))
    }

    private func save(_ new: AuthSession) {
        session = new
        if let data = try? JSONEncoder().encode(new) { Keychain.save(data, sessionKey) }
    }

    private func validAccessToken() async throws -> String {
        guard let current = session else { throw APIError(message: "Please sign in again.") }
        if current.expiresAt.timeIntervalSinceNow > 60 { return current.accessToken }
        var parts = URLComponents(url: SupabaseConfig.url.appendingPathComponent("auth/v1/token"), resolvingAgainstBaseURL: false)!
        parts.queryItems = [URLQueryItem(name: "grant_type", value: "refresh_token")]
        let body = try JSONSerialization.data(withJSONObject: ["refresh_token": current.refreshToken])
        do {
            let data = try await send(parts.url!, method: "POST", body: body, auth: false)
            try storeSession(from: data)
        } catch let error as APIError where error.message.localizedCaseInsensitiveContains("refresh")
                    || error.message.localizedCaseInsensitiveContains("invalid") {
            signOut()
            throw APIError(message: "Your sign-in expired. Please sign in again.")
        }
        return session?.accessToken ?? ""
    }

    // MARK: Database

    /// Set when someone works at more than one studio: their studio lists show only the studio they picked.
    static var studioScope: String?
    static let studioTables: Set<String> = ["developist_requests", "developist_projects", "developist_meetings", "developist_charges",
                                            "developist_changes", "developist_checkpoints"]

    func select<T: Decodable>(_ table: String, _ query: [String: String] = [:]) async throws -> [T] {
        var query = query
        if let scope = API.studioScope, API.studioTables.contains(table), query["studio_id"] == nil, query["id"] == nil {
            query["studio_id"] = "eq.\(scope)"
        }
        #if DEBUG
        if Demo.role != nil { return try decoder.decode([T].self, from: Demo.rows(table, query)) }
        #endif
        var q = query; if q["select"] == nil { q["select"] = "*" }
        let data = try await send(restURL(table, q), method: "GET")
        return try decoder.decode([T].self, from: data)
    }

    /// Inserts one row and returns it.
    func insert<T: Decodable>(_ table: String, _ row: [String: Any]) async throws -> T {
        #if DEBUG
        if Demo.role != nil {
            guard let first = try decoder.decode([T].self, from: Demo.insert(table, row)).first else { throw APIError(message: "Nothing came back.") }
            return first
        }
        #endif
        let body = try JSONSerialization.data(withJSONObject: row)
        let data = try await send(restURL(table), method: "POST", body: body, headers: ["Prefer": "return=representation"])
        guard let first = try decoder.decode([T].self, from: data).first else { throw APIError(message: "Nothing came back. Try again.") }
        return first
    }

    func insertMany(_ table: String, _ rows: [[String: Any]]) async throws {
        #if DEBUG
        if Demo.role != nil { for r in rows { try Demo.insert(table, r) }; return }
        #endif
        let body = try JSONSerialization.data(withJSONObject: rows)
        try await send(restURL(table), method: "POST", body: body, headers: ["Prefer": "return=minimal"])
    }

    func update(_ table: String, id: UUID, _ patch: [String: Any]) async throws {
        #if DEBUG
        if Demo.role != nil { Demo.update(table, ["id": "eq.\(id.uuidString.lowercased())"], patch); return }
        #endif
        let body = try JSONSerialization.data(withJSONObject: patch)
        try await send(restURL(table, ["id": "eq.\(id.uuidString.lowercased())"]), method: "PATCH", body: body,
                       headers: ["Prefer": "return=minimal"])
    }

    func updateWhere(_ table: String, _ query: [String: String], _ patch: [String: Any]) async throws {
        #if DEBUG
        if Demo.role != nil { Demo.update(table, query, patch); return }
        #endif
        let body = try JSONSerialization.data(withJSONObject: patch)
        try await send(restURL(table, query), method: "PATCH", body: body, headers: ["Prefer": "return=minimal"])
    }

    func delete(_ table: String, id: UUID) async throws {
        #if DEBUG
        if Demo.role != nil { Demo.delete(table, ["id": "eq.\(id.uuidString.lowercased())"]); return }
        #endif
        try await send(restURL(table, ["id": "eq.\(id.uuidString.lowercased())"]), method: "DELETE", headers: ["Prefer": "return=minimal"])
    }

    func rpcVoid(_ function: String, _ params: [String: Any] = [:]) async throws {
        #if DEBUG
        if Demo.role != nil { _ = try Demo.rpc(function, params); return }
        #endif
        let body = try JSONSerialization.data(withJSONObject: params)
        try await send(restURL("rpc/\(function)"), method: "POST", body: body)
    }

    func rpc<R: Decodable>(_ function: String, _ params: [String: Any] = [:]) async throws -> R {
        #if DEBUG
        if Demo.role != nil {
            let value = try Demo.rpc(function, params)
            return try decoder.decode(R.self, from: JSONSerialization.data(withJSONObject: value, options: .fragmentsAllowed))
        }
        #endif
        let body = try JSONSerialization.data(withJSONObject: params)
        let data = try await send(restURL("rpc/\(function)"), method: "POST", body: body)
        return try decoder.decode(R.self, from: data)
    }

    // MARK: Files (private bucket, one folder per project)

    func listFiles(project: UUID) async throws -> [ProjectFile] {
        #if DEBUG
        if Demo.role != nil { return try decoder.decode([ProjectFile].self, from: Demo.files) }
        #endif
        let body = try JSONSerialization.data(withJSONObject: [
            "prefix": project.uuidString.lowercased(), "limit": 200,
            "sortBy": ["column": "created_at", "order": "desc"]])
        let data = try await send(SupabaseConfig.url.appendingPathComponent("storage/v1/object/list/\(SupabaseConfig.bucket)"),
                                  method: "POST", body: body)
        return try decoder.decode([ProjectFile].self, from: data).filter { !$0.name.hasPrefix(".") && $0.id != nil }
    }

    func upload(_ data: Data, project: UUID, name: String, contentType: String) async throws {
        #if DEBUG
        if Demo.role != nil { return }
        #endif
        let safe = name.replacingOccurrences(of: "[^A-Za-z0-9._-]", with: "-", options: .regularExpression)
        let stamp = Int(Date().timeIntervalSince1970)
        let path = "\(project.uuidString.lowercased())/\(stamp)-\(safe)"
        try await send(SupabaseConfig.url.appendingPathComponent("storage/v1/object/\(SupabaseConfig.bucket)/\(path)"),
                       method: "POST", body: data, contentType: contentType)
    }

    /// Uploads into a subfolder of the project (for checkpoint pictures) and returns the stored path.
    func uploadImage(_ data: Data, project: UUID, folder: String) async throws -> String {
        let stamp = Int(Date().timeIntervalSince1970 * 1000)
        let path = "\(project.uuidString.lowercased())/\(folder)/\(stamp).jpg"
        #if DEBUG
        if Demo.role != nil { return path }
        #endif
        try await send(SupabaseConfig.url.appendingPathComponent("storage/v1/object/\(SupabaseConfig.bucket)/\(path)"),
                       method: "POST", body: data, contentType: "image/jpeg")
        return path
    }

    /// A link that works for an hour, for any stored path.
    func signedURL(path: String) async throws -> URL {
        #if DEBUG
        if Demo.role != nil { throw APIError(message: "Sample pictures aren't stored online.") }
        #endif
        let body = try JSONSerialization.data(withJSONObject: ["expiresIn": 3600])
        let data = try await send(SupabaseConfig.url.appendingPathComponent("storage/v1/object/sign/\(SupabaseConfig.bucket)/\(path)"),
                                  method: "POST", body: body)
        struct Reply: Decodable { let signedURL: String }
        let reply = try JSONDecoder().decode(Reply.self, from: data)
        guard let url = URL(string: SupabaseConfig.url.absoluteString + "/storage/v1" + reply.signedURL) else {
            throw APIError(message: "Couldn't open that picture.")
        }
        return url
    }

    /// A link that works for five minutes.
    func signedURL(project: UUID, name: String) async throws -> URL {
        #if DEBUG
        if Demo.role != nil { throw APIError(message: "Sample files can't be opened.") }
        #endif
        let path = "\(project.uuidString.lowercased())/\(name)"
        let body = try JSONSerialization.data(withJSONObject: ["expiresIn": 300])
        let data = try await send(SupabaseConfig.url.appendingPathComponent("storage/v1/object/sign/\(SupabaseConfig.bucket)/\(path)"),
                                  method: "POST", body: body)
        struct Reply: Decodable { let signedURL: String }
        let reply = try JSONDecoder().decode(Reply.self, from: data)
        guard let url = URL(string: SupabaseConfig.url.absoluteString + "/storage/v1" + reply.signedURL) else {
            throw APIError(message: "Couldn't open that file.")
        }
        return url
    }

    // MARK: Edge function (request form and studio notifications)

    @discardableResult
    func function(_ name: String, _ payload: [String: Any], auth: Bool) async throws -> Data {
        #if DEBUG
        if Demo.role != nil { try? await Task.sleep(for: .milliseconds(700)); return Demo.function(payload) }
        #endif
        let body = try JSONSerialization.data(withJSONObject: payload)
        return try await send(SupabaseConfig.url.appendingPathComponent("functions/v1/\(name)"), method: "POST", body: body, auth: auth)
    }

    // MARK: Plumbing

    private func restURL(_ path: String, _ query: [String: String] = [:]) -> URL {
        var parts = URLComponents(url: SupabaseConfig.url.appendingPathComponent("rest/v1/\(path)"), resolvingAgainstBaseURL: false)!
        if !query.isEmpty {
            parts.queryItems = query.sorted { $0.key < $1.key }.map { URLQueryItem(name: $0.key, value: $0.value) }
        }
        return parts.url!
    }

    @discardableResult
    private func send(_ url: URL, method: String, body: Data? = nil, contentType: String = "application/json",
                      auth: Bool = true, headers: [String: String] = [:]) async throws -> Data {
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.timeoutInterval = 30
        request.setValue(SupabaseConfig.publishableKey, forHTTPHeaderField: "apikey")
        if auth {
            request.setValue("Bearer \(try await validAccessToken())", forHTTPHeaderField: "Authorization")
        }
        if let body {
            request.httpBody = body
            request.setValue(contentType, forHTTPHeaderField: "Content-Type")
        }
        for (key, value) in headers { request.setValue(value, forHTTPHeaderField: key) }

        let result: (Data, URLResponse)
        do {
            result = try await URLSession.shared.data(for: request)
        } catch {
            throw APIError(message: "Couldn't reach The Developist. Check your connection and try again.")
        }
        let (data, response) = result
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else { throw APIError(message: Self.message(from: data, status: status)) }
        return data
    }

    static let notLiveYet = "This part of the app isn't switched on yet. Please try again soon."

    private static func message(from data: Data, status: Int) -> String {
        if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            // A table or function that isn't set up on the server yet (PostgREST
            // PGRST205 / PGRST202, or a 404 from a missing function): show a calm
            // note instead of the raw database text.
            let code = json["code"] as? String ?? ""
            let raw = (json["message"] as? String ?? "") + (json["msg"] as? String ?? "")
            if code == "PGRST205" || code == "PGRST202" || code == "42P01" || code == "42883"
                || raw.contains("Could not find the") || raw.contains("does not exist") {
                return notLiveYet
            }
            for key in ["msg", "message", "error_description", "error"] {
                if let text = json[key] as? String, !text.isEmpty { return text }
            }
        }
        if status == 429 { return "Too many tries. Please wait a minute and try again." }
        return "Something went wrong (\(status)). Please try again."
    }
}

enum Keychain {
    private static func query(_ key: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: "com.conniexu.developist",
         kSecAttrAccount as String: key]
    }

    static func save(_ data: Data, _ key: String) {
        SecItemDelete(query(key) as CFDictionary)
        var item = query(key)
        item[kSecValueData as String] = data
        item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        SecItemAdd(item as CFDictionary, nil)
    }

    static func load(_ key: String) -> Data? {
        var item = query(key)
        item[kSecReturnData as String] = true
        item[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: AnyObject?
        guard SecItemCopyMatching(item as CFDictionary, &result) == errSecSuccess else { return nil }
        return result as? Data
    }

    static func delete(_ key: String) { SecItemDelete(query(key) as CFDictionary) }
}
