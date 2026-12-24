import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

public struct SupabaseConfig: Sendable {
    public var url: URL
    public var key: String

    /// nil เมื่อยังไม่ได้ใส่ค่าใน Config.swift
    public init?(url: String, key: String) {
        guard let u = URL(string: url.trimmed), u.scheme == "https" || u.host == "127.0.0.1", u.host != nil, !key.trimmed.isEmpty else { return nil }
        self.url = u
        self.key = key.trimmed
    }
}

public struct Session: Codable, Hashable, Sendable {
    public var accessToken: String
    public var refreshToken: String
    public var expiresAt: Date
}

/// ที่เก็บ token (ในแอปคือ Keychain)
public protocol SessionStore: Sendable {
    func load() -> Session?
    func save(_ session: Session?)
}

enum JSON: Encodable, Sendable {
    case string(String), int(Int), strings([String]), null, raw([String: JSON])
    case encodable(any Encodable & Sendable)

    func encode(to encoder: any Encoder) throws {
        var c = encoder.singleValueContainer()
        switch self {
        case .string(let v): try c.encode(v)
        case .int(let v): try c.encode(v)
        case .strings(let v): try c.encode(v)
        case .null: try c.encodeNil()
        case .raw(let v): try c.encode(v)
        case .encodable(let v): try v.encode(to: encoder)
        }
    }
    static func id(_ v: UUID) -> JSON { .string(v.uuidString.lowercased()) }
}

/// คุยกับ Supabase ผ่าน REST ตรง ๆ ไม่ต้องใช้ไลบรารีเพิ่ม
public actor SupabaseBackend: Backend {
    private let config: SupabaseConfig
    private let store: any SessionStore
    private let http: URLSession
    private var session: Session?
    private var refreshing: Task<Session, any Error>?

    public init(config: SupabaseConfig, store: any SessionStore) {
        self.config = config
        self.store = store
        let c = URLSessionConfiguration.ephemeral
        c.timeoutIntervalForRequest = 20
        c.requestCachePolicy = .reloadIgnoringLocalCacheData
        http = URLSession(configuration: c)
        session = store.load()
    }

    public var isSignedIn: Bool { session != nil }

    // MARK: บัญชี

    private struct TokenReply: Decodable {
        var access_token: String?
        var refresh_token: String?
        var expires_in: Double?
        var identities: [Identity]?
        struct Identity: Decodable {}
    }

    private func adopt(_ r: TokenReply) -> Bool {
        guard let a = r.access_token, let b = r.refresh_token else { return false }
        set(Session(accessToken: a, refreshToken: b, expiresAt: Date().addingTimeInterval(r.expires_in ?? 3600)))
        return true
    }

    private func set(_ s: Session?) {
        session = s
        store.save(s)
    }

    /// คืน true ถ้าเข้าใช้ได้เลย, false ถ้าต้องยืนยันอีเมลด้วยรหัสก่อน
    public func signUp(name: String, email: String, password: String) async throws -> Bool {
        let r: TokenReply = try await auth("signup", ["email": .string(email), "password": .string(password), "data": .raw(["name": .string(name)])])
        if adopt(r) { return true }
        // เปิดยืนยันอีเมลอยู่ Supabase จะไม่บอกตรง ๆ ว่าอีเมลซ้ำ แต่ส่ง identities ว่างมา
        if r.identities?.isEmpty == true { throw AppError.message("อีเมลนี้มีบัญชีอยู่แล้ว") }
        return false
    }

    public func signIn(email: String, password: String) async throws {
        let r: TokenReply = try await auth("token?grant_type=password", ["email": .string(email), "password": .string(password)])
        guard adopt(r) else { throw AppError.message("เข้าสู่ระบบไม่สำเร็จ ลองใหม่อีกครั้ง") }
    }

    public func requestReset(email: String) async throws {
        _ = try await request("POST", "auth/v1/recover", body: ["email": .string(email)], token: nil)
    }

    public enum CodeKind: String, Sendable { case signup, recovery }

    public func verify(email: String, code: String, kind: CodeKind) async throws {
        let r: TokenReply = try await auth("verify", ["type": .string(kind.rawValue), "email": .string(email), "token": .string(code)])
        guard adopt(r) else { throw AppError.message("รหัสไม่ถูกต้องหรือหมดอายุ") }
    }

    public func setPassword(_ password: String) async throws {
        _ = try await authorized("PUT", "auth/v1/user", body: ["password": .string(password)])
    }

    public func signOut() async {
        if let token = session?.accessToken { _ = try? await request("POST", "auth/v1/logout?scope=local", body: nil, token: token) }
        set(nil)
    }

    public func deleteAccount() async throws {
        _ = try await rpc("delete_account", [:])
        set(nil)
    }

    private func auth<T: Decodable>(_ path: String, _ body: [String: JSON]) async throws -> T {
        try decode(try await request("POST", "auth/v1/" + path, body: body, token: nil))
    }

    // MARK: ข้อมูล

    public func snapshot() async throws -> Snapshot { try decode(try await rpc("app_snapshot", [:])) }

    public func createTrip(_ i: TripInfo) async throws -> UUID {
        try decode(try await rpc("create_trip", ["p_name": .string(i.name), "p_dest": .string(i.dest), "p_start": .string(i.start), "p_end": .string(i.end)]))
    }
    public func preview(code: String) async throws -> TripPreview { try decode(try await rpc("preview_trip", ["p_code": .string(code)])) }
    public func join(code: String, claim: UUID?) async throws -> UUID {
        try decode(try await rpc("join_trip", ["p_code": .string(code), "p_claim": claim.map(JSON.id) ?? .null]))
    }

    public func send(_ change: Change) async throws {
        switch change {
        case .profile(let p):
            try await patch("profiles", p.id, [
                "name": .string(p.name), "bio": .string(p.bio), "color": .string(p.color),
                "prompt_pay": p.promptPay.map(JSON.string) ?? .null, "banks": .encodable(p.banks), "prefs": .encodable(p.prefs),
            ])
        case .editTrip(let id, let i):
            try await patch("trips", id, ["name": .string(i.name), "dest": .string(i.dest), "start_date": .string(i.start), "end_date": .string(i.end)])
        case .deleteTrip(let id): try await delete("trips", id)
        case .addMember(let trip, let m):
            _ = try await authorized("POST", "rest/v1/members", body: ["id": .id(m.id), "trip_id": .id(trip), "name": .string(m.name), "color": .string(m.color)])
        case .saveActivity(let trip, let a):
            try await upsert("activities", a.id, trip, ["day": .int(a.day), "time": .string(a.time), "title": .string(a.title), "place": .string(a.place), "note": .string(a.note)])
        case .deleteActivity(_, let id): try await delete("activities", id)
        case .saveBill(let trip, let b):
            try await upsert("bills", b.id, trip, ["title": .string(b.title), "amount": .int(b.amount), "payer": .id(b.payer), "split": .strings(b.split.map { $0.uuidString.lowercased() })])
        case .deleteBill(_, let id): try await delete("bills", id)
        case .addTransfer(let trip, let t):
            try await upsert("transfers", t.id, trip, ["from_member": .id(t.from), "to_member": .id(t.to), "amount": .int(t.amount)])
        case .deleteTransfer(_, let id): try await delete("transfers", id)
        case .saveHotel(let trip, let h): try await upsert("hotels", h.id, trip, ["name": .string(h.name), "price": .int(h.price)])
        case .deleteHotel(_, let id): try await delete("hotels", id)
        case .vote(_, let hotel, let member, let on):
            if on {
                _ = try await authorized("POST", "rest/v1/votes", body: ["hotel_id": .id(hotel), "member_id": .id(member)], prefer: "resolution=ignore-duplicates,return=minimal")
            } else {
                _ = try await authorized("DELETE", "rest/v1/votes?hotel_id=eq.\(hotel.uuidString)&member_id=eq.\(member.uuidString)", body: nil)
            }
        }
    }

    private func rpc(_ name: String, _ body: [String: JSON]) async throws -> Data {
        try await authorized("POST", "rest/v1/rpc/" + name, body: body, prefer: nil)
    }
    private func upsert(_ table: String, _ id: UUID, _ trip: UUID, _ values: [String: JSON]) async throws {
        let body = values.merging(["id": .id(id), "trip_id": .id(trip)]) { a, _ in a }
        _ = try await authorized("POST", "rest/v1/\(table)?on_conflict=id", body: body, prefer: "resolution=merge-duplicates,return=minimal")
    }
    private func patch(_ table: String, _ id: UUID, _ values: [String: JSON]) async throws {
        _ = try await authorized("PATCH", "rest/v1/\(table)?id=eq.\(id.uuidString)", body: values)
    }
    private func delete(_ table: String, _ id: UUID) async throws {
        _ = try await authorized("DELETE", "rest/v1/\(table)?id=eq.\(id.uuidString)", body: nil)
    }

    // MARK: HTTP

    /// token ที่ยังไม่หมดอายุ ถ้าหลายคำขอมาพร้อมกันจะต่ออายุแค่ครั้งเดียว
    private func freshToken(force: Bool = false) async throws -> String {
        if let refreshing { return try await refreshing.value.accessToken }
        guard let s = session else { throw AppError.signedOut }
        if !force, s.expiresAt.timeIntervalSinceNow > 60 { return s.accessToken }
        let task = Task { () throws -> Session in
            let r: TokenReply = try await self.auth("token?grant_type=refresh_token", ["refresh_token": .string(s.refreshToken)])
            guard self.adopt(r), let new = self.session else { throw AppError.signedOut }
            return new
        }
        refreshing = task
        defer { refreshing = nil }
        do { return try await task.value.accessToken } catch AppError.offline { throw AppError.offline } catch {
            // เซิร์ฟเวอร์ปฏิเสธ token จริง ๆ เท่านั้นจึงให้ออกจากระบบ
            if case AppError.message(let m) = error, m == Self.serverTrouble { throw error }
            set(nil)
            throw AppError.signedOut
        }
    }

    private func authorized(_ method: String, _ path: String, body: [String: JSON]?, prefer: String? = "return=minimal") async throws -> Data {
        do { return try await request(method, path, body: body, token: try await freshToken(), prefer: prefer) } catch HTTPFailure.unauthorized {
            do { return try await request(method, path, body: body, token: try await freshToken(force: true), prefer: prefer) } catch HTTPFailure.unauthorized {
                set(nil)
                throw AppError.signedOut
            }
        }
    }

    private enum HTTPFailure: Error { case unauthorized }
    private static let serverTrouble = "เซิร์ฟเวอร์มีปัญหา ลองใหม่อีกครั้ง"

    private func request(_ method: String, _ path: String, body: [String: JSON]?, token: String?, prefer: String? = nil) async throws -> Data {
        guard let url = URL(string: config.url.absoluteString.trimmingCharacters(in: CharacterSet(charactersIn: "/")) + "/" + path) else {
            throw AppError.message(Self.serverTrouble)
        }
        var r = URLRequest(url: url)
        r.httpMethod = method
        r.setValue(config.key, forHTTPHeaderField: "apikey")
        r.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let token { r.setValue("Bearer " + token, forHTTPHeaderField: "Authorization") }
        if let prefer { r.setValue(prefer, forHTTPHeaderField: "Prefer") }
        if let body { r.httpBody = try JSONEncoder().encode(body) }

        let data: Data, response: URLResponse
        do { (data, response) = try await http.data(for: r) } catch is CancellationError { throw CancellationError() } catch { throw AppError.offline }
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        if (200..<300).contains(status) { return data }
        if status == 401, token != nil { throw HTTPFailure.unauthorized }
        throw AppError.message(Self.explain(status, data))
    }

    private struct ErrorReply: Decodable {
        var error_code: String?
        var code: String?
        var message: String?
        enum Keys: String, CodingKey { case error_code, code, message, msg }
        init(from decoder: any Decoder) throws {
            let c = try decoder.container(keyedBy: Keys.self)
            error_code = try? c.decode(String.self, forKey: .error_code)
            code = try? c.decode(String.self, forKey: .code) // บางเวอร์ชันส่งเป็นตัวเลข
            message = (try? c.decode(String.self, forKey: .message)) ?? (try? c.decode(String.self, forKey: .msg))
        }
    }

    static func explain(_ status: Int, _ data: Data) -> String {
        let e = try? JSONDecoder().decode(ErrorReply.self, from: data)
        switch e?.error_code ?? e?.code ?? "" {
        case "invalid_credentials": return "อีเมลหรือรหัสผ่านไม่ถูกต้อง"
        case "user_already_exists", "email_exists": return "อีเมลนี้มีบัญชีอยู่แล้ว"
        case "email_not_confirmed": return "ยังไม่ได้ยืนยันอีเมล"
        case "weak_password": return "รหัสผ่านง่ายเกินไป ลองตั้งให้ยาวขึ้น"
        case "same_password": return "รหัสผ่านใหม่ต้องไม่ซ้ำกับรหัสเดิม"
        case "otp_expired", "otp_disabled": return "รหัสไม่ถูกต้องหรือหมดอายุ"
        case "email_address_invalid", "validation_failed": return "อีเมลนี้ใช้ไม่ได้"
        case "email_address_not_authorized": return "เซิร์ฟเวอร์ยังส่งอีเมลหาคุณไม่ได้ (ผู้ดูแลต้องตั้งค่า SMTP)"
        case "over_email_send_rate_limit", "over_request_rate_limit": return "ลองบ่อยเกินไป รอสักครู่แล้วลองใหม่"
        case "signup_disabled": return "ปิดรับสมัครอยู่"
        default: break
        }
        switch e?.message ?? "" {
        case "TRIP_NOT_FOUND": return "ไม่พบทริปจากรหัสนี้ ลองเช็กตัวสะกดอีกครั้ง"
        case "ALREADY_CLAIMED": return "มีคนใช้ชื่อนี้ไปแล้ว เลือกใหม่อีกครั้ง"
        default: break
        }
        return status == 429 ? "ลองบ่อยเกินไป รอสักครู่แล้วลองใหม่" : status >= 500 ? serverTrouble : "ทำรายการไม่สำเร็จ ข้อมูลอาจเพิ่งถูกแก้หรือลบไป"
    }

    private func decode<T: Decodable>(_ data: Data) throws -> T {
        do { return try JSONDecoder().decode(T.self, from: data) } catch { throw AppError.message(Self.serverTrouble) }
    }
}
