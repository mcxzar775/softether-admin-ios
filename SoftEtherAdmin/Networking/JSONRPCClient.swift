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
            return "管理员密码错误，或当前账号没有权限"
        case .rpc(_, let message):
            return message.isEmpty ? "VPN Server 返回错误" : message
        case .invalidResponse:
            return "服务器返回了无法解析的数据。请确认 JSON-RPC 已启用（2019 年 6 月之后的 SoftEther）。"
        case .network(let message):
            return message
        }
    }

    static func from(urlError error: URLError, allowInsecure: Bool) -> SoftEtherError {
        switch error.code {
        case .serverCertificateUntrusted, .serverCertificateHasUnknownRoot,
             .serverCertificateHasBadDate, .serverCertificateNotYetValid,
             .secureConnectionFailed:
            if allowInsecure {
                return .network("TLS 握手失败。请检查地址、端口，以及服务器是否开启 HTTPS JSON-RPC。")
            }
            return .network("证书不受信任。SoftEther 默认使用自签名证书，请在连接配置里打开「允许自签名证书」。")
        case .timedOut:
            return .network("连接超时。腾讯云等安全组经常只放行 5555/1194，443 和 992 从外网会一直卡住。请改用端口 5555，并打开「允许自签名证书」。")
        case .cannotFindHost:
            return .network("找不到主机")
        case .cannotConnectToHost:
            return .network("无法连接到主机。请检查地址、端口和防火墙。")
        case .notConnectedToInternet:
            return .network("当前没有网络连接")
        default:
            return .network(error.localizedDescription)
        }
    }
}

final class JSONRPCClient {
    private let endpoint: URL
    private let hubName: String
    private let password: String
    private let session: URLSession
    private let trustDelegate: TLSTrustDelegate
    private var rpcID: Int = 0
    private let lock = NSLock()

    init(endpoint: URL, hubName: String, password: String, allowInsecureTLS: Bool) {
        self.endpoint = endpoint
        self.hubName = hubName
        self.password = password
        self.trustDelegate = TLSTrustDelegate(allowInsecure: allowInsecureTLS)
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 15
        config.timeoutIntervalForResource = 20
        config.waitsForConnectivity = false
        config.httpShouldUsePipelining = false
        config.tlsMinimumSupportedProtocolVersion = .TLSv12
        self.session = URLSession(configuration: config, delegate: trustDelegate, delegateQueue: nil)
    }

    func call(_ method: String, params: [String: Any] = [:]) async throws -> JSONObject {
        let id = nextID()
        let body: [String: Any] = [
            "jsonrpc": "2.0",
            "id": id,
            "method": method,
            "params": params
        ]
        let data = try JSONSerialization.data(withJSONObject: body, options: [])

        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json; charset=utf-8", forHTTPHeaderField: "Content-Type")
        request.setValue("SoftEtherAdmin/1.0", forHTTPHeaderField: "User-Agent")
        // Empty X-VPNADMIN-HUBNAME can break some SoftEther builds. Omit it for server-admin mode.
        let hub = hubName.trimmingCharacters(in: .whitespacesAndNewlines)
        if !hub.isEmpty {
            request.setValue(hub, forHTTPHeaderField: "X-VPNADMIN-HUBNAME")
        }
        request.setValue(password, forHTTPHeaderField: "X-VPNADMIN-PASSWORD")
        let basic = Data("administrator:\(password)".utf8).base64EncodedString()
        request.setValue("Basic \(basic)", forHTTPHeaderField: "Authorization")
        request.httpBody = data

        let responseData: Data
        let response: URLResponse
        do {
            (responseData, response) = try await session.data(for: request)
        } catch let error as URLError {
            throw SoftEtherError.from(urlError: error, allowInsecure: trustDelegate.allowInsecure)
        } catch {
            throw SoftEtherError.network(error.localizedDescription)
        }

        guard let http = response as? HTTPURLResponse else {
            throw SoftEtherError.invalidResponse
        }
        if http.statusCode == 401 || http.statusCode == 403 {
            throw SoftEtherError.unauthorized
        }
        guard (200...299).contains(http.statusCode) else {
            throw SoftEtherError.http(http.statusCode)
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
