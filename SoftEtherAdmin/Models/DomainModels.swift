import Foundation

enum UserAuthType: Int, CaseIterable, Identifiable {
    case anonymous = 0
    case password = 1
    case userCert = 2
    case rootCert = 3
    case radius = 4
    case ntDomain = 5

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .anonymous: return "匿名"
        case .password: return "密码"
        case .userCert: return "用户证书"
        case .rootCert: return "根证书"
        case .radius: return "RADIUS"
        case .ntDomain: return "NT 域"
        }
    }
}

enum HubType: Int {
    case standalone = 0
    case staticHub = 1
    case dynamicHub = 2

    var title: String {
        switch self {
        case .standalone: return "独立"
        case .staticHub: return "静态"
        case .dynamicHub: return "动态"
        }
    }
}

enum ServerType: Int {
    case standalone = 0
    case farmController = 1
    case farmMember = 2

    var title: String {
        switch self {
        case .standalone: return "独立服务器"
        case .farmController: return "集群控制器"
        case .farmMember: return "集群成员"
        }
    }
}

struct ServerInfo: Equatable {
    var productName: String
    var version: String
    var buildInfo: String
    var hostName: String
    var type: ServerType
    var osProduct: String
    var osVersion: String

    init(_ json: JSONObject) {
        productName = json.string("ServerProductName_str")
        version = json.string("ServerVersionString_str")
        buildInfo = json.string("ServerBuildInfoString_str")
        hostName = json.string("ServerHostName_str")
        type = ServerType(rawValue: json.int("ServerType_u32")) ?? .standalone
        osProduct = json.string("OsProductName_str")
        osVersion = json.string("OsVersion_str")
    }
}

struct ServerStatus: Equatable {
    var type: ServerType
    var tcpConnections: Int
    var hubCount: Int
    var sessions: Int
    var users: Int
    var groups: Int
    var macTables: Int
    var ipTables: Int
    var startTime: Date?
    var currentTime: Date?
    var usedPhys: UInt64
    var totalPhys: UInt64
    var traffic: TrafficStats

    init(_ json: JSONObject) {
        type = ServerType(rawValue: json.int("ServerType_u32")) ?? .standalone
        tcpConnections = json.int("NumTcpConnections_u32")
        hubCount = json.int("NumHubTotal_u32")
        sessions = json.int("NumSessionsTotal_u32")
        users = json.int("NumUsers_u32")
        groups = json.int("NumGroups_u32")
        macTables = json.int("NumMacTables_u32")
        ipTables = json.int("NumIpTables_u32")
        startTime = json.date("StartTime_dt")
        currentTime = json.date("CurrentTime_dt")
        usedPhys = json.uint64("UsedPhys_u64")
        totalPhys = json.uint64("TotalPhys_u64")
        traffic = TrafficStats.from(json)
    }

    var memoryRatio: Double {
        guard totalPhys > 0 else { return 0 }
        return Double(usedPhys) / Double(totalPhys)
    }
}

struct HubSummary: Identifiable, Equatable {
    var name: String
    var online: Bool
    var type: HubType
    var users: Int
    var groups: Int
    var sessions: Int
    var logins: Int
    var lastLogin: Date?
    var lastComm: Date?
    var created: Date?
    var traffic: TrafficStats

    var id: String { name }

    init(_ json: JSONObject) {
        name = json.string("HubName_str")
        online = json.bool("Online_bool")
        type = HubType(rawValue: json.int("HubType_u32")) ?? .standalone
        users = json.int("NumUsers_u32")
        groups = json.int("NumGroups_u32")
        sessions = json.int("NumSessions_u32")
        logins = json.int("NumLogin_u32")
        lastLogin = json.date("LastLoginTime_dt")
        lastComm = json.date("LastCommTime_dt")
        created = json.date("CreatedTime_dt")
        traffic = TrafficStats.from(json, prefix: "Ex.")
    }
}

struct HubStatus: Equatable {
    var name: String
    var online: Bool
    var type: HubType
    var sessions: Int
    var clientSessions: Int
    var bridgeSessions: Int
    var users: Int
    var groups: Int
    var accessLists: Int
    var macTables: Int
    var ipTables: Int
    var logins: Int
    var secureNAT: Bool
    var lastLogin: Date?
    var lastComm: Date?
    var traffic: TrafficStats

    init(_ json: JSONObject) {
        name = json.string("HubName_str")
        online = json.bool("Online_bool")
        type = HubType(rawValue: json.int("HubType_u32")) ?? .standalone
        sessions = json.int("NumSessions_u32")
        clientSessions = json.int("NumSessionsClient_u32")
        bridgeSessions = json.int("NumSessionsBridge_u32")
        users = json.int("NumUsers_u32")
        groups = json.int("NumGroups_u32")
        accessLists = json.int("NumAccessLists_u32")
        macTables = json.int("NumMacTables_u32")
        ipTables = json.int("NumIpTables_u32")
        logins = json.int("NumLogin_u32")
        secureNAT = json.bool("SecureNATEnabled_bool")
        lastLogin = json.date("LastLoginTime_dt")
        lastComm = json.date("LastCommTime_dt")
        traffic = TrafficStats.from(json)
    }
}

struct HubConfig: Equatable {
    var name: String
    var online: Bool
    var maxSession: Int
    var noEnum: Bool
    var type: HubType

    init(_ json: JSONObject) {
        name = json.string("HubName_str")
        online = json.bool("Online_bool")
        maxSession = json.int("MaxSession_u32")
        noEnum = json.bool("NoEnum_bool")
        type = HubType(rawValue: json.int("HubType_u32")) ?? .standalone
    }
}

struct UserSummary: Identifiable, Equatable {
    var name: String
    var group: String
    var realName: String
    var note: String
    var auth: UserAuthType
    var logins: Int
    var lastLogin: Date?
    var denyAccess: Bool
    var expires: Date?
    var hasExpiry: Bool
    var traffic: TrafficStats

    var id: String { name }

    init(_ json: JSONObject) {
        name = json.string("Name_str")
        group = json.string("GroupName_str")
        realName = json.string("Realname_utf")
        note = json.string("Note_utf")
        auth = UserAuthType(rawValue: json.int("AuthType_u32")) ?? .anonymous
        logins = json.int("NumLogin_u32")
        lastLogin = json.date("LastLoginTime_dt")
        denyAccess = json.bool("DenyAccess_bool")
        expires = json.date("Expires_dt")
        hasExpiry = json.bool("IsExpiresFilled_bool")
        traffic = TrafficStats.from(json, prefix: "Ex.")
    }
}

struct SessionSummary: Identifiable, Equatable {
    var name: String
    var username: String
    var clientIP: String
    var hostname: String
    var packetSize: UInt64
    var packetNum: UInt64
    var currentTCP: Int
    var isLink: Bool
    var isSecureNAT: Bool
    var isBridge: Bool
    var created: Date?
    var lastComm: Date?

    var id: String { name }

    var kindLabel: String {
        if isSecureNAT { return "SecureNAT" }
        if isLink { return "级联" }
        if isBridge { return "网桥" }
        return "客户端"
    }

    init(_ json: JSONObject) {
        name = json.string("Name_str")
        username = json.string("Username_str")
        clientIP = json.string("ClientIP_ip")
        hostname = json.string("Hostname_str")
        packetSize = json.uint64("PacketSize_u64")
        packetNum = json.uint64("PacketNum_u64")
        currentTCP = json.int("CurrentNumTcp_u32")
        isLink = json.bool("LinkMode_bool")
        isSecureNAT = json.bool("SecureNATMode_bool")
        isBridge = json.bool("BridgeMode_bool")
        created = json.date("CreatedTime_dt")
        lastComm = json.date("LastCommTime_dt")
    }
}

struct ListenerItem: Identifiable, Equatable {
    var port: Int
    var enabled: Bool
    var error: Bool

    var id: Int { port }

    init(_ json: JSONObject) {
        port = json.int("Ports_u32")
        enabled = json.bool("Enables_bool")
        error = json.bool("Errors_bool")
    }
}

struct DhcpLease: Identifiable, Equatable {
    var id: Int
    var ip: String
    var hostname: String
    var leased: Date?
    var expires: Date?

    init(_ json: JSONObject) {
        id = json.int("Id_u32")
        ip = json.string("IpAddress_ip")
        hostname = json.string("Hostname_str")
        leased = json.date("LeasedTime_dt")
        expires = json.date("ExpireTime_dt")
    }
}

struct SecureNATStatus: Equatable {
    var tcp: Int
    var udp: Int
    var icmp: Int
    var dns: Int
    var dhcpClients: Int
    var kernelMode: Bool

    init(_ json: JSONObject) {
        tcp = json.int("NumTcpSessions_u32")
        udp = json.int("NumUdpSessions_u32")
        icmp = json.int("NumIcmpSessions_u32")
        dns = json.int("NumDnsSessions_u32")
        dhcpClients = json.int("NumDhcpClients_u32")
        kernelMode = json.bool("IsKernelMode_bool")
    }
}

struct IPsecSettings: Equatable {
    var l2tpRaw: Bool
    var l2tpIPsec: Bool
    var etherIP: Bool
    var secret: String
    var defaultHub: String

    init(_ json: JSONObject = JSONObject()) {
        l2tpRaw = json.bool("L2TP_Raw_bool")
        l2tpIPsec = json.bool("L2TP_IPsec_bool")
        etherIP = json.bool("EtherIP_IPsec_bool")
        secret = json.string("IPsec_Secret_str")
        defaultHub = json.string("L2TP_DefaultHub_str")
    }

    var params: [String: Any] {
        [
            "L2TP_Raw_bool": l2tpRaw,
            "L2TP_IPsec_bool": l2tpIPsec,
            "EtherIP_IPsec_bool": etherIP,
            "IPsec_Secret_str": secret,
            "L2TP_DefaultHub_str": defaultHub
        ]
    }
}

struct OpenVPNSettings: Equatable {
    var enableOpenVPN: Bool
    var enableSSTP: Bool
    var ports: String

    init(_ json: JSONObject = JSONObject()) {
        enableOpenVPN = json.bool("EnableOpenVPN_bool")
        enableSSTP = json.bool("EnableSSTP_bool")
        ports = json.string("OpenVPNPortList_str")
    }

    var params: [String: Any] {
        [
            "EnableOpenVPN_bool": enableOpenVPN,
            "EnableSSTP_bool": enableSSTP,
            "OpenVPNPortList_str": ports
        ]
    }
}
