import Foundation
import Network

/// SoftEther's HTTPS listener multiplexes VPN + HTTP, often without ALPN.
/// URLSession then fails TLS on iOS; a raw HTTP/1.1 client does not.
final class HTTP1Client {
    var allowInsecure: Bool
    private let queue = DispatchQueue(label: "app.softether.admin.http1")

    init(allowInsecure: Bool) {
        self.allowInsecure = allowInsecure
    }

    func post(url: URL, headers: [String: String], body: Data) async throws -> (status: Int, data: Data) {
        guard let host = url.host else { throw SoftEtherError.invalidURL }
        let port = UInt16(url.port ?? ((url.scheme == "https") ? 443 : 80))
        let useTLS = (url.scheme == "https")

        var lastError: Error = SoftEtherError.network("TLS 握手失败")
        // Prefer TLS 1.2: SoftEther TLS 1.3 + no ALPN often breaks iOS URLSession/Network.
        for maxTLS: tls_protocol_version_t in [.TLSv12, .TLSv13] {
            do {
                return try await sendOnce(
                    host: host,
                    port: port,
                    useTLS: useTLS,
                    maxTLS: maxTLS,
                    url: url,
                    headers: headers,
                    body: body
                )
            } catch {
                lastError = error
            }
        }
        throw mapped(lastError)
    }

    private func sendOnce(
        host: String,
        port: UInt16,
        useTLS: Bool,
        maxTLS: tls_protocol_version_t,
        url: URL,
        headers: [String: String],
        body: Data
    ) async throws -> (status: Int, data: Data) {
        let tcp = NWProtocolTCP.Options()
        tcp.connectionTimeout = 12
        tcp.noDelay = true
        tcp.enableKeepalive = false

        let params: NWParameters
        if useTLS {
            let tls = NWProtocolTLS.Options()
            let sec = tls.securityProtocolOptions
            sec_protocol_options_set_min_tls_protocol_version(sec, .TLSv12)
            sec_protocol_options_set_max_tls_protocol_version(sec, maxTLS)
            sec_protocol_options_add_tls_application_protocol(sec, "http/1.1")
            if allowInsecure {
                sec_protocol_options_set_peer_authentication_required(sec, false)
                sec_protocol_options_set_verify_block(sec, { _, _, complete in
                    complete(true)
                }, queue)
            }
            params = NWParameters(tls: tls, tcp: tcp)
        } else {
            params = NWParameters(tls: nil, tcp: tcp)
        }
        params.allowLocalEndpointReuse = true

        let nwHost: NWEndpoint.Host
        if let v4 = IPv4Address(host) {
            nwHost = .ipv4(v4)
        } else if let v6 = IPv6Address(host) {
            nwHost = .ipv6(v6)
        } else {
            nwHost = .name(host, nil)
        }

        let connection = NWConnection(host: nwHost, port: NWEndpoint.Port(rawValue: port)!, using: params)
        defer { connection.cancel() }

        return try await withTimeout(seconds: 18) {
            try await self.connect(connection)
            let request = self.buildRequest(host: host, port: Int(port), path: url.path.isEmpty ? "/api/" : url.path, headers: headers, body: body)
            try await self.send(connection, request)
            return try await self.receiveHTTP(connection)
        }
    }

    private func withTimeout<T>(seconds: TimeInterval, _ operation: @escaping () async throws -> T) async throws -> T {
        try await withThrowingTaskGroup(of: T.self) { group in
            group.addTask { try await operation() }
            group.addTask {
                try await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
                throw SoftEtherError.network("连接超时。请确认端口是 5555，Hub 名称留空，并打开「允许自签名证书」。")
            }
            guard let result = try await group.next() else {
                throw SoftEtherError.network("连接失败")
            }
            group.cancelAll()
            return result
        }
    }

    private func connect(_ connection: NWConnection) async throws {
        try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
            let lock = NSLock()
            var resumed = false
            func resumeOnce(_ body: () -> Void) {
                lock.lock()
                defer { lock.unlock() }
                guard !resumed else { return }
                resumed = true
                body()
            }
            connection.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    resumeOnce { cont.resume() }
                case .failed(let error):
                    resumeOnce { cont.resume(throwing: error) }
                case .waiting(let error):
                    // Keep waiting for DNS / path; only fail on real errors later.
                    _ = error
                case .cancelled:
                    resumeOnce { cont.resume(throwing: SoftEtherError.network("连接已取消")) }
                default:
                    break
                }
            }
            connection.start(queue: queue)
        }
    }

    private func send(_ connection: NWConnection, _ data: Data) async throws {
        try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
            connection.send(content: data, completion: .contentProcessed { error in
                if let error {
                    cont.resume(throwing: error)
                } else {
                    cont.resume()
                }
            })
        }
    }

    private func receiveHTTP(_ connection: NWConnection) async throws -> (status: Int, data: Data) {
        var buffer = Data()
        let deadline = Date().addingTimeInterval(20)
        while Date() < deadline {
            let chunk: Data = try await withCheckedThrowingContinuation { cont in
                connection.receive(minimumIncompleteLength: 1, maximumLength: 64 * 1024) { data, _, isComplete, error in
                    if let error {
                        cont.resume(throwing: error)
                        return
                    }
                    var next = data ?? Data()
                    if isComplete, next.isEmpty, buffer.isEmpty {
                        cont.resume(throwing: SoftEtherError.invalidResponse)
                        return
                    }
                    cont.resume(returning: next)
                }
            }
            buffer.append(chunk)
            if let parsed = try parseHTTP(buffer) {
                return parsed
            }
            if chunk.isEmpty {
                break
            }
        }
        throw SoftEtherError.network("连接超时。请确认端口是 5555，并且已打开「允许自签名证书」。")
    }

    private func parseHTTP(_ buffer: Data) throws -> (status: Int, data: Data)? {
        guard let headerEnd = buffer.range(of: Data("\r\n\r\n".utf8)) else { return nil }
        let headerData = buffer.subdata(in: buffer.startIndex..<headerEnd.lowerBound)
        guard let headerText = String(data: headerData, encoding: .isoLatin1) else {
            throw SoftEtherError.invalidResponse
        }
        let lines = headerText.split(separator: "\r\n", omittingEmptySubsequences: false)
        guard let statusLine = lines.first else { throw SoftEtherError.invalidResponse }
        let statusParts = statusLine.split(separator: " ")
        guard statusParts.count >= 2, let status = Int(statusParts[1]) else {
            throw SoftEtherError.invalidResponse
        }

        var contentLength: Int?
        var chunked = false
        for line in lines.dropFirst() {
            let lower = line.lowercased()
            if lower.hasPrefix("content-length:") {
                let value = line.split(separator: ":", maxSplits: 1).last?.trimmingCharacters(in: .whitespaces)
                contentLength = Int(value ?? "")
            }
            if lower.hasPrefix("transfer-encoding:") && lower.contains("chunked") {
                chunked = true
            }
        }

        let bodyStart = headerEnd.upperBound
        let body = buffer.subdata(in: bodyStart..<buffer.endIndex)
        if let contentLength {
            if body.count < contentLength { return nil }
            return (status, Data(body.prefix(contentLength)))
        }
        if chunked {
            if let decoded = decodeChunked(body) {
                return (status, decoded)
            }
            return nil
        }
        return (status, body)
    }

    private func decodeChunked(_ data: Data) -> Data? {
        var remaining = data
        var out = Data()
        while !remaining.isEmpty {
            guard let lineEnd = remaining.range(of: Data("\r\n".utf8)) else { return nil }
            let sizeText = String(data: remaining.subdata(in: remaining.startIndex..<lineEnd.lowerBound), encoding: .ascii) ?? ""
            guard let size = Int(sizeText, radix: 16) else { return nil }
            remaining = remaining.subdata(in: lineEnd.upperBound..<remaining.endIndex)
            if size == 0 { return out }
            guard remaining.count >= size + 2 else { return nil }
            out.append(remaining.prefix(size))
            remaining = remaining.dropFirst(size)
            if remaining.starts(with: Data("\r\n".utf8)) {
                remaining = remaining.dropFirst(2)
            }
        }
        return nil
    }

    private func buildRequest(host: String, port: Int, path: String, headers: [String: String], body: Data) -> Data {
        var path = path
        if path.isEmpty { path = "/" }
        var lines: [String] = [
            "POST \(path) HTTP/1.1",
            "Host: \(host):\(port)",
            "Content-Length: \(body.count)",
            "Connection: close",
            "Accept: application/json"
        ]
        for (key, value) in headers {
            lines.append("\(key): \(value)")
        }
        var message = lines.joined(separator: "\r\n") + "\r\n\r\n"
        var data = Data(message.utf8)
        data.append(body)
        return data
    }

    private func mapped(_ error: Error) -> SoftEtherError {
        if let se = error as? SoftEtherError { return se }
        let text = error.localizedDescription.lowercased()
        if text.contains("tls") || text.contains("ssl") || text.contains("handshake") || text.contains("-9806") || text.contains("-9824") {
            return .network("TLS 握手失败。请打开「允许自签名证书」，端口用 5555。")
        }
        return .network(error.localizedDescription)
    }
}
