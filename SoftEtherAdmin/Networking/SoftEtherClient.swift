import Foundation

struct EndpointBuilder {
    static func url(from profile: ServerProfile) throws -> URL {
        var host = profile.host.trimmingCharacters(in: .whitespacesAndNewlines)
        var port = profile.port
        var useTLS = profile.useTLS

        if let parsed = URL(string: host), let parsedHost = parsed.host, parsed.scheme == "https" || parsed.scheme == "http" {
            host = parsedHost
            if let parsedPort = parsed.port { port = parsedPort }
            useTLS = parsed.scheme == "https"
        }

        if host.hasPrefix("[") && host.hasSuffix("]") {
            host.removeFirst()
            host.removeLast()
        }

        if !host.contains("://"), host.filter({ $0 == ":" }).count == 1, let idx = host.lastIndex(of: ":") {
            let portPart = String(host[host.index(after: idx)...])
            if let parsedPort = Int(portPart), (1...65535).contains(parsedPort) {
                port = parsedPort
                host = String(host[..<idx])
            }
        }

        guard !host.isEmpty, (1...65535).contains(port) else {
            throw SoftEtherError.invalidURL
        }

        var components = URLComponents()
        components.scheme = useTLS ? "https" : "http"
        components.host = host
        components.port = port
        components.path = "/api/"
        guard let url = components.url else { throw SoftEtherError.invalidURL }
        return url
    }
}

final class SoftEtherClient {
    let profile: ServerProfile
    private let rpc: JSONRPCClient

    init(profile: ServerProfile, password: String) throws {
        self.profile = profile
        let url = try EndpointBuilder.url(from: profile)
        self.rpc = JSONRPCClient(
            endpoint: url,
            hubName: profile.hubName,
            password: password,
            allowInsecureTLS: profile.allowInsecureTLS
        )
    }

    func call(_ method: String, _ params: [String: Any] = [:]) async throws -> JSONObject {
        try await rpc.call(method, params: params)
    }

    func connectProbe() async throws -> ServerInfo {
        ServerInfo(try await call("GetServerInfo"))
    }

    func serverStatus() async throws -> ServerStatus {
        ServerStatus(try await call("GetServerStatus"))
    }

    func enumHubs() async throws -> [HubSummary] {
        try await call("EnumHub").array("HubList").map(HubSummary.init)
    }

    func createHub(name: String, password: String, online: Bool, maxSession: Int) async throws {
        _ = try await call("CreateHub", [
            "HubName_str": name,
            "AdminPasswordPlainText_str": password,
            "Online_bool": online,
            "MaxSession_u32": maxSession,
            "NoEnum_bool": false,
            "HubType_u32": 0
        ])
    }

    func deleteHub(name: String) async throws {
        _ = try await call("DeleteHub", ["HubName_str": name])
    }

    func setHubOnline(name: String, online: Bool) async throws {
        _ = try await call("SetHubOnline", [
            "HubName_str": name,
            "Online_bool": online
        ])
    }

    func hubStatus(name: String) async throws -> HubStatus {
        HubStatus(try await call("GetHubStatus", ["HubName_str": name]))
    }

    func getHub(name: String) async throws -> HubConfig {
        HubConfig(try await call("GetHub", ["HubName_str": name]))
    }

    func setHub(_ config: HubConfig, adminPassword: String = "") async throws {
        _ = try await call("SetHub", [
            "HubName_str": config.name,
            "AdminPasswordPlainText_str": adminPassword,
            "Online_bool": config.online,
            "MaxSession_u32": config.maxSession,
            "NoEnum_bool": config.noEnum,
            "HubType_u32": config.type.rawValue
        ])
    }

    func enumUsers(hub: String) async throws -> [UserSummary] {
        try await call("EnumUser", ["HubName_str": hub]).array("UserList").map(UserSummary.init)
    }

    func createPasswordUser(hub: String, name: String, realName: String, note: String, password: String, group: String) async throws {
        var params: [String: Any] = [
            "HubName_str": hub,
            "Name_str": name,
            "Realname_utf": realName,
            "Note_utf": note,
            "AuthType_u32": UserAuthType.password.rawValue,
            "Auth_Password_str": password
        ]
        if !group.isEmpty {
            params["GroupName_str"] = group
        }
        _ = try await call("CreateUser", params)
    }

    func deleteUser(hub: String, name: String) async throws {
        _ = try await call("DeleteUser", [
            "HubName_str": hub,
            "Name_str": name
        ])
    }

    func getUser(hub: String, name: String) async throws -> JSONObject {
        try await call("GetUser", [
            "HubName_str": hub,
            "Name_str": name
        ])
    }

    func setUser(_ user: JSONObject) async throws {
        _ = try await call("SetUser", user.raw)
    }

    func setUserPassword(hub: String, name: String, password: String) async throws {
        var user = try await getUser(hub: hub, name: name)
        user.set("AuthType_u32", UserAuthType.password.rawValue)
        user.set("Auth_Password_str", password)
        try await setUser(user)
    }

    func setUserDenied(hub: String, name: String, denied: Bool) async throws {
        var user = try await getUser(hub: hub, name: name)
        user.set("UsePolicy_bool", true)
        user.set("policy:Access_bool", !denied)
        try await setUser(user)
    }

    func enumSessions(hub: String) async throws -> [SessionSummary] {
        try await call("EnumSession", ["HubName_str": hub]).array("SessionList").map(SessionSummary.init)
    }

    func deleteSession(hub: String, name: String) async throws {
        _ = try await call("DeleteSession", [
            "HubName_str": hub,
            "Name_str": name
        ])
    }

    func enumListeners() async throws -> [ListenerItem] {
        try await call("EnumListener").array("ListenerList").map(ListenerItem.init)
    }

    func enableListener(port: Int, enabled: Bool) async throws {
        _ = try await call("EnableListener", [
            "Port_u32": port,
            "Enable_bool": enabled
        ])
    }

    func createListener(port: Int, enabled: Bool) async throws {
        _ = try await call("CreateListener", [
            "Port_u32": port,
            "Enable_bool": enabled
        ])
    }

    func deleteListener(port: Int) async throws {
        _ = try await call("DeleteListener", ["Port_u32": port])
    }

    func enableSecureNAT(hub: String) async throws {
        _ = try await call("EnableSecureNAT", ["HubName_str": hub])
    }

    func disableSecureNAT(hub: String) async throws {
        _ = try await call("DisableSecureNAT", ["HubName_str": hub])
    }

    func secureNATStatus(hub: String) async throws -> SecureNATStatus {
        SecureNATStatus(try await call("GetSecureNATStatus", ["HubName_str": hub]))
    }

    func enumDHCP(hub: String) async throws -> [DhcpLease] {
        try await call("EnumDHCP", ["HubName_str": hub]).array("DhcpTable").map(DhcpLease.init)
    }

    func ipsecSettings() async throws -> IPsecSettings {
        IPsecSettings(try await call("GetIPsecServices"))
    }

    func setIPsecSettings(_ settings: IPsecSettings) async throws {
        _ = try await call("SetIPsecServices", settings.params)
    }

    func openVPNSettings() async throws -> OpenVPNSettings {
        OpenVPNSettings(try await call("GetOpenVpnSstpConfig"))
    }

    func setOpenVPNSettings(_ settings: OpenVPNSettings) async throws {
        _ = try await call("SetOpenVpnSstpConfig", settings.params)
    }

    func flush() async throws {
        _ = try await call("Flush")
    }

    func reboot() async throws {
        _ = try await call("RebootServer")
    }
}
