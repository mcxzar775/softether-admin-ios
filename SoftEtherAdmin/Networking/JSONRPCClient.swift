import Foundation

enum SoftEtherError: LocalizedError, Equatable {
    case invalidURL
    case http(Int)
    case unauthorized
    case rpc(code: Int, message: String)
    case invalidResponse
    case network(String)

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "服务器地址无效"
        case .http(let code):
            return "HTTP \(code)"
        case .unauthorized:
            return "管理员密码错误，或当前账号没有权限。整机管理请把 Hub 名称留空。"
        case .rpc(_, let message):
            return message.isEmpty ? "VPN Server 返回错误" : message
        case .invalidResponse:
            return "服务器返回了无法解析的数据。请确认 JSON-RPC 已启用（2019 年 6 月之后的 SoftEther）。"
        case .network(let message):
            return message
        }
    }
}

final class JSONRPCClient {
    private let endpoint: URL
    private let hubName: String
    private let password: String
    private let transport: HTTP1Client
    private var rpcID: Int = 0
    private let lock = NSLock()

    init(endpoint: URL, hubName: String, password: String, allowInsecureTLS: Bool) {
        self.endpoint = endpoint
        self.hubName = hubName
        self.password = password
        self.transport = HTTP1Client(allowInsecure: allowInsecureTLS)
    }

    func call(_ method: String, params: [String: Any] = [:]) async throws -> JSONObject {
        let id = nextID()
        let payload: [String: Any] = [
            "jsonrpc": "2.0",
            "id": id,
            "method": method,
            "params": params
        ]
        let data = try JSONSerialization.data(withJSONObject: payload, options: [])

        var headers: [String: String] = [
            "Content-Type": "application/json; charset=utf-8",
            "User-Agent": "SoftEtherAdmin/1.1",
            "X-VPNADMIN-PASSWORD": password
        ]
        let hub = hubName.trimmingCharacters(in: .whitespacesAndNewlines)
        if !hub.isEmpty {
            headers["X-VPNADMIN-HUBNAME"] = hub
        }
        let basicUser = hub.isEmpty ? "administrator" : hub
        let basic = Data("\(basicUser):\(password)".utf8).base64EncodedString()
        headers["Authorization"] = "Basic \(basic)"

        let status: Int
        let responseData: Data
        do {
            (status, responseData) = try await transport.post(url: endpoint, headers: headers, body: data)
        } catch let error as SoftEtherError {
            throw error
        } catch {
            throw SoftEtherError.network(error.localizedDescription)
        }

        if status == 401 || status == 403 {
            throw SoftEtherError.unauthorized
        }
        guard (200...299).contains(status) else {
            throw SoftEtherError.http(status)
        }

        guard let object = try JSONSerialization.jsonObject(with: responseData) as? [String: Any] else {
            throw SoftEtherError.invalidResponse
        }

        if let error = object["error"] as? [String: Any] {
            let code = (error["code"] as? NSNumber)?.intValue ?? 0
            let message = (error["message"] as? String) ?? "RPC 错误"
            if code == -32604 || message.lowercased().contains("access denied") || message.lowercased().contains("password") {
                throw SoftEtherError.unauthorized
            }
            throw SoftEtherError.rpc(code: code, message: message)
        }

        if let result = object["result"] as? [String: Any] {
            return JSONObject(result)
        }
        if object["result"] is NSNull || object["result"] == nil {
            return JSONObject()
        }
        throw SoftEtherError.invalidResponse
    }

    private func nextID() -> String {
        lock.lock()
        defer { lock.unlock() }
        rpcID += 1
        return "se-\(rpcID)-\(Int(Date().timeIntervalSince1970))"
    }
}
